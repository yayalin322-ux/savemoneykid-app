package com.yayalin.savemoneykid;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import java.time.ZonedDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Device-local last-seen prices. No profile, network write, or remote notification service. */
public final class PriceWatches {
    private static final String CHANNEL="smk-price-changes";
    enum Change { NONE, DOWN, UP }
    static Change compare(Integer before,int current,boolean manual,boolean tracked,boolean enabled){
        if(before==null||!enabled||(!manual&&!tracked)||current==before)return Change.NONE;
        if(current<before)return Change.DOWN;
        return manual?Change.UP:Change.NONE;
    }
    private static final int FALLBACK_HOUR=21;
    static int activeHour(int[] counts){
        int best=FALLBACK_HOUR;
        for(int i=0;i<24;i++)if(counts[i]>counts[best])best=i;
        return best<7&&counts[best]<3?FALLBACK_HOUR:best;
    }
    /** Null means outside quiet hours. Otherwise the next local occurrence of active hour :05. */
    static ZonedDateTime quietDelivery(ZonedDateTime now,int active){
        if(now.getHour()>=7)return null;
        ZonedDateTime next=now.toLocalDate().atTime(active,5).atZone(now.getZone());
        return next.isAfter(now)?next:now.toLocalDate().plusDays(1).atTime(active,5).atZone(now.getZone());
    }
    private final Context context;
    private final SharedPreferences preferences;
    PriceWatches(Context context){this.context=context;preferences=context.getSharedPreferences("local_price_watches_v1",Context.MODE_PRIVATE);}
    void recordOpen(){
        String[] recent=preferences.getString("open_hours", "").split(",");
        StringBuilder next=new StringBuilder();
        for(int i=Math.max(0,recent.length-599);i<recent.length;i++)if(!recent[i].isEmpty())next.append(recent[i]).append(',');
        next.append(ZonedDateTime.now().getHour());
        preferences.edit().putString("open_hours",next.toString()).apply();
    }
    int usualHour(){return usualHour(java.util.Collections.emptyList());}
    int usualHour(java.util.List<Expense> ledger){
        int[] counts=new int[24];
        for(String value:preferences.getString("open_hours", "").split(",")){
            try{int hour=Integer.parseInt(value);if(hour>=0&&hour<24)counts[hour]++;}catch(NumberFormatException ignored){ }
        }
        java.time.ZoneId zone=java.time.ZoneId.systemDefault();
        for(Expense expense:ledger)if(expense.spentAt>0)counts[java.time.Instant.ofEpochMilli(expense.spentAt).atZone(zone).getHour()]++;
        return activeHour(counts);
    }
    boolean enabled(){return preferences.getBoolean("enabled",true);}
    void setEnabled(boolean enabled){preferences.edit().putBoolean("enabled",enabled).apply();}
    boolean watching(String id){return preferences.getStringSet("manual",java.util.Collections.emptySet()).contains(id);}
    void toggle(Catalog.Product product){
        Set<String> list=new HashSet<>(preferences.getStringSet("manual",java.util.Collections.emptySet()));
        if(!list.remove(product.id))list.add(product.id);
        preferences.edit().putStringSet("manual",list).apply();
        rememberPrice(product);
    }
    void rememberPrice(Catalog.Product product){
        if(Catalog.usingRemote()&&!preferences.contains("price:"+product.id))
            preferences.edit().putInt("price:"+product.id,product.price).apply();
    }
    void seen(Catalog.Product product){
        if(!Catalog.usingRemote())return;
        Set<String> ids=new HashSet<>(preferences.getStringSet("seen_ids",java.util.Collections.emptySet()));
        if(ids.size()<1000)ids.add(product.id);
        preferences.edit().putStringSet("seen_ids",ids).apply();
        rememberPrice(product);
    }
    void evaluate(List<Catalog.Product> feed,Set<String> cart){
        if(!Catalog.usingRemote())return;
        Set<String> manual=preferences.getStringSet("manual",java.util.Collections.emptySet());
        Set<String> seen=preferences.getStringSet("seen_ids",java.util.Collections.emptySet());
        SharedPreferences.Editor update=preferences.edit();
        for(Catalog.Product p:feed){
            boolean watching=manual.contains(p.id), tracking=cart.contains(p.id)||seen.contains(p.id);
            if(!watching&&!tracking)continue;
            String key="price:"+p.id;
            Integer before=preferences.contains(key)?preferences.getInt(key,0):null;
            Change change=compare(before,p.price,watching,tracking,enabled());
            if(change!=Change.NONE)send(p,before,change,watching);
            if(before==null||before!=p.price)update.putInt(key,p.price);
        }
        update.apply();
    }
    private void send(Catalog.Product p,int before,Change change,boolean manual){
        String title=change==Change.UP?"關注商品價格變動":manual?"關注商品降價了":"追蹤商品降價了";
        String line=p.name+" 從 "+MainActivity.money(before)+(change==Change.UP?" 漲到 ":" 降到 ")+MainActivity.money(p.price)+"。";
        String key=(manual?"manual_":"auto_")+p.id;
        ZonedDateTime delivery=quietDelivery(ZonedDateTime.now(),usualHour());
        if(delivery==null){post(context,key,title,line);return;}
        AlarmManager clock=context.getSystemService(AlarmManager.class);
        if(clock==null)return;
        // A private, immutable broadcast; a new pending change for the same item replaces the old one.
        Intent intent=new Intent(context,QuietReceiver.class)
            .setData(new android.net.Uri.Builder().scheme("smk").authority("local-price-notice").appendPath(key).build())
            .putExtra("agePolicyChecked",true).putExtra("ageRestricted",p.restricted)
            .putExtra("key",key).putExtra("title",title).putExtra("line",line);
        PendingIntent pending=PendingIntent.getBroadcast(context,0,intent,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        // Do not request the exact-alarm permission. Android may dispatch later under battery restrictions.
        clock.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,delivery.toInstant().toEpochMilli(),pending);
    }
    public static final class QuietReceiver extends BroadcastReceiver {
        @Override public void onReceive(Context context,Intent intent){
            String key=intent.getStringExtra("key"),title=intent.getStringExtra("title"),line=intent.getStringExtra("line");
            boolean safe=intent.getBooleanExtra("agePolicyChecked",false)&&!intent.getBooleanExtra("ageRestricted",true);
            if(key!=null&&title!=null&&line!=null&&(safe||LocalAgeGate.allowsRestricted(context))&&new PriceWatches(context).enabled())post(context,key,title,line);
        }
    }
    void clearVisibleNotices(){
        NotificationManager manager=context.getSystemService(NotificationManager.class);
        if(manager==null)return;
        for(android.service.notification.StatusBarNotification n:manager.getActiveNotifications())
            if(n.getTag()!=null&&n.getTag().startsWith(CHANNEL+":"))manager.cancel(n.getTag(),n.getId());
    }
    private static void post(Context context,String key,String title,String line){
        NotificationManager manager=context.getSystemService(NotificationManager.class);
        if(manager==null||!manager.areNotificationsEnabled())return;
        manager.createNotificationChannel(new NotificationChannel(CHANNEL,"商品價格變動",NotificationManager.IMPORTANCE_DEFAULT));
        NotificationChannel channel=manager.getNotificationChannel(CHANNEL);
        if(channel==null||channel.getImportance()==NotificationManager.IMPORTANCE_NONE)return;
        Intent intent=new Intent(context,MainActivity.class).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent tap=PendingIntent.getActivity(context,0,intent,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        Notification notification=new Notification.Builder(context,CHANNEL).setSmallIcon(R.drawable.notification_price)
            .setContentTitle(title).setContentText(line).setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(tap).setAutoCancel(true).build();
        try{manager.notify(CHANNEL+":"+key,0,notification);}catch(SecurityException ignored){ }
    }
}
