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

/** Optional daily device notification; no ledger values appear in the notification. */
public final class LedgerReminder extends BroadcastReceiver {
    static final String OPEN="com.savemoneykid.action.OPEN_LEDGER_NOTIFICATION";
    private static final String FIRE="com.savemoneykid.action.DAILY_LEDGER_LOCAL";
    private static final String CHANNEL="smk-daily-ledger";
    private static final int NOTICE=4211;
    private static SharedPreferences prefs(Context c){return c.getSharedPreferences("local_ledger_reminder",Context.MODE_PRIVATE);}
    static boolean enabled(Context c){return prefs(c).getBoolean("enabled",false);}
    static void enabled(Context c,boolean value){prefs(c).edit().putBoolean("enabled",value).apply();}
    static ZonedDateTime next(ZonedDateTime now,int hour){
        ZonedDateTime target=now.toLocalDate().atTime(hour,0).atZone(now.getZone());
        return target.isAfter(now)?target:now.toLocalDate().plusDays(1).atTime(hour,0).atZone(now.getZone());
    }
    private static PendingIntent trigger(Context ctx){
        return PendingIntent.getBroadcast(ctx,NOTICE,new Intent(ctx,LedgerReminder.class).setAction(FIRE),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
    }
    static void update(Context c,java.util.List<Expense> ledger,boolean refresh){
        AlarmManager alarm=c.getSystemService(AlarmManager.class);if(alarm==null)return;
        SharedPreferences state=prefs(c);
        if(!enabled(c)){
            if(state.contains("time")){alarm.cancel(trigger(c));state.edit().remove("time").remove("hour").apply();}
            NotificationManager manager=c.getSystemService(NotificationManager.class);if(manager!=null)manager.cancel(NOTICE);
            return;
        }
        NotificationManager manager=c.getSystemService(NotificationManager.class);
        if(manager==null||!manager.areNotificationsEnabled())return;
        ZonedDateTime now=ZonedDateTime.now();
        int hour=new PriceWatches(c).usualHour(ledger);
        long scheduled=state.getLong("time",0), current=now.toInstant().toEpochMilli();
        if(!refresh&&state.getInt("hour",-1)==hour&&scheduled>current-2*60*60_000L)return;
        long when=next(now,hour).toInstant().toEpochMilli();
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,when,trigger(c));
        state.edit().putLong("time",when).putInt("hour",hour).apply();
    }
    @Override public void onReceive(Context context,Intent intent){
        if(!enabled(context))return;
        if(FIRE.equals(intent.getAction())){
            SharedPreferences state=prefs(context);String day=ZonedDateTime.now().toLocalDate().toString();
            long delay=System.currentTimeMillis()-state.getLong("time",0);
            if(delay>=0&&delay<=4*60*60_000L&&!day.equals(state.getString("last_day",""))&&post(context))
                state.edit().putString("last_day",day).apply();
        }
        update(context,new ExpenseStore(context.getFilesDir()).all(),true);
    }
    private static boolean post(Context c){
        NotificationManager manager=c.getSystemService(NotificationManager.class);
        if(manager==null||!manager.areNotificationsEnabled())return false;
        manager.createNotificationChannel(new NotificationChannel(CHANNEL,"每天記帳提醒",NotificationManager.IMPORTANCE_DEFAULT));
        NotificationChannel channel=manager.getNotificationChannel(CHANNEL);
        if(channel==null||channel.getImportance()==NotificationManager.IMPORTANCE_NONE)return false;
        Intent open=new Intent(c,MainActivity.class).setAction(OPEN).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent action=PendingIntent.getActivity(c,NOTICE,open,PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
        Notification notice=new Notification.Builder(c,CHANNEL).setSmallIcon(R.drawable.notification_price)
            .setContentTitle("記一筆").setContentText("今天有花錢嗎？滑一下就記好。")
            .setContentIntent(action).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).build();
        try{manager.notify(NOTICE,notice);return true;}catch(SecurityException ignored){return false;}
    }
}
