package com.yayalin.savemoneykid;

import android.content.Intent;
import android.os.Looper;
import android.graphics.Bitmap;
import android.view.View;
import android.view.MotionEvent;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONObject;
import static org.junit.Assert.*;
import static org.robolectric.Shadows.shadowOf;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.GraphicsMode;
import java.util.*;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=33,qualifiers="zh-rTW-w390dp-h840dp-xhdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
public class PreviewTest {
    @org.junit.Before public void testCatalog(){Catalog.useDemo();}
    static MainActivity app(){org.robolectric.RuntimeEnvironment.getApplication().getSharedPreferences("preview_local",0).edit().putInt("legal_version",2).commit();LocalAgeGate.save(org.robolectric.RuntimeEnvironment.getApplication(),null);return Robolectric.buildActivity(MainActivity.class).setup().get();}
    interface Match{boolean test(View v);}
    static View find(View root,Match m){if(m.test(root))return root;if(root instanceof ViewGroup){ViewGroup g=(ViewGroup)root; for(int i=0;i<g.getChildCount();i++){View t=find(g.getChildAt(i),m);if(t!=null)return t;}}return null;}
    static View root(MainActivity a){return a.getWindow().getDecorView();}
    static View text(MainActivity a,String s){return find(root(a),v->v instanceof TextView&&s.contentEquals(((TextView)v).getText()));}
    static View exactDesc(MainActivity a,String s){return find(root(a),v->s.equals(v.getContentDescription()));}
    static View containsText(MainActivity a,String q){return find(root(a),v->v instanceof TextView&&((TextView)v).getText().toString().contains(q));}
    static final String FIXTURE="{\"products\":["
        +"{\"id\":1,\"displayName\":\"測試綠茶\",\"category\":\"飲料\",\"currentPrice\":25,\"lowestRecordedPrice\":20,\"recentHighPrice\":40,\"isAtRecordedLow\":false,\"imageUrl\":\"https://img.example/a.png\",\"affiliateUrl\":\"https://aff.example/1\",\"coupangUrl\":\"https://www.tw.coupang.com/products/1\",\"createdAt\":\"2026-12-10T00:00:00Z\",\"lastPriceCheckedAt\":\"2026-12-15T11:00:00Z\",\"sparkline30d\":[{\"price\":40,\"recordedAt\":\"2026-12-01T00:00:00Z\"},{\"price\":30,\"recordedAt\":\"2026-12-08T00:00:00Z\"},{\"price\":25,\"recordedAt\":\"2026-12-15T00:00:00Z\"}]},"
        +"{\"id\":2,\"displayName\":\"測試咖啡\",\"category\":\"飲料\",\"currentPrice\":99,\"lowestRecordedPrice\":99,\"recentHighPrice\":99,\"isAtRecordedLow\":true,\"imageUrl\":\"https://img.example/b.png\",\"affiliateUrl\":\"https://aff.example/2\",\"coupangUrl\":\"https://www.tw.coupang.com/products/2\",\"createdAt\":\"2026-12-01T00:00:00Z\",\"lastPriceCheckedAt\":\"2026-12-15T11:00:00Z\",\"sparkline30d\":[{\"price\":99,\"recordedAt\":\"2026-12-15T00:00:00Z\"}]}]}";
    static void clickUp(View v){assertNotNull(v);while(!v.isClickable()&&v.getParent() instanceof View)v=(View)v.getParent();assertTrue(v.performClick());}
    static void click(MainActivity a,String s){View v=text(a,s);assertNotNull(s,v);clickUp(v);}
    static void openProductByName(MainActivity a,String name){
        clickUp(exactDesc(a,"搜尋商品"));EditText search=(EditText)find(root(a),v->v instanceof EditText);assertNotNull(search);
        search.setText("隨行杯");
        Catalog.Product target=Catalog.ALL.stream().filter(product->product.name.equals(name)).findFirst().orElseThrow();
        clickUp(exactDesc(a,name+"，範例價 "+MainActivity.money(target.price)));
    }
    static void setAmount(MainActivity a,String value){EditText field=(EditText)find(root(a),v->v instanceof EditText&&"0".contentEquals(((EditText)v).getHint()));assertNotNull(field);field.setText(value);}
    static void snap(MainActivity a,String name)throws Exception{shadowOf(Looper.getMainLooper()).idleFor(java.time.Duration.ofMillis(400));Bitmap b=VisualRenderTest.render(root(a),780,1680);VisualRenderTest.savePng(b,"preview-"+name+".png");b.recycle();}
    static void skip(MainActivity a){if(text(a,"略過剩餘題目")!=null)click(a,"略過剩餘題目");if(text(a,"略過導覽")!=null)click(a,"略過導覽");}

    @Test public void liveCatalogPurchaseAndTargetDrop()throws Exception{
        MainActivity a=app();skip(a);
        try{
        assertEquals(2,Catalog.useRemote(FIXTURE));assertTrue(Catalog.usingRemote());
        Catalog.Product tea=Catalog.byId("cp1");assertNotNull(tea);
        assertEquals(25,tea.price);assertEquals(20,tea.low());assertEquals(40,tea.average);
        assertEquals("https://aff.example/1",tea.link);assertEquals("飲料",tea.category);
        a.showTab(1);assertNotNull(text(a,"商品與價格來自酷澎，每小時同步；點進商品可用分潤連結購買。"));
        click(a,"測試綠茶");
        assertNotNull(text(a,"酷澎目前價格"));assertNotNull(containsText(a,"近 30 天最低"));assertNotNull(containsText(a,"上次查價：12/15"));
        assertNotNull(text(a,"價格變動提醒"));
        click(a,"價格變動提醒");assertNotNull(text(a,"價格變動會通知你"));
        assertTrue(new PriceWatches(a).watching("cp1"));
        snap(a,"parity-price-watch");
        click(a,"價格變動會通知你");assertFalse(new PriceWatches(a).watching("cp1"));
        snap(a,"live-detail");
        click(a,"前往購買");
        android.content.Intent started=shadowOf(a).getNextStartedActivity();
        assertNotNull(started);assertEquals(android.content.Intent.ACTION_VIEW,started.getAction());assertEquals("https://aff.example/1",started.getDataString());
        a.getSharedPreferences("local_target_prices",0).edit().putInt("cp1",30).commit();
        MainActivity.checkTargetDrops(a);
        android.app.NotificationManager nm=(android.app.NotificationManager)a.getSystemService(android.content.Context.NOTIFICATION_SERVICE);
        java.util.List<android.app.Notification> notes=shadowOf(nm).getAllNotifications();
        assertEquals(1,notes.size());
        assertTrue(notes.get(0).extras.getCharSequence(android.app.Notification.EXTRA_TITLE).toString().contains("達到目標價"));
        assertTrue(notes.get(0).extras.getCharSequence(android.app.Notification.EXTRA_TEXT).toString().contains("測試綠茶"));
        MainActivity.checkTargetDrops(a);
        assertEquals(1,shadowOf(nm).getAllNotifications().size());
        a.showTab(3);click(a,"通知");assertNotNull(text(a,"降價自動通知"));clickUp(exactDesc(a,"返回"));click(a,"資料");assertNotNull(text(a,"商品資料"));assertNotNull(containsText(a,"deals.yayalin.com"));
        click(a,"隱私權政策");assertNotNull(containsText(a,"圖片中轉載入商品圖片"));assertNotNull(containsText(a,"不會轉送你的 IP 位址"));assertNotNull(containsText(a,"導購參數"));
        }finally{Catalog.useDemo();}
    }
    @Test public void legalConsentGateThenSettings()throws Exception{
        MainActivity a=Robolectric.buildActivity(MainActivity.class).setup().get();
        assertNotNull(text(a,"我已了解"));assertNotNull(text(a,"隱私權政策"));assertNotNull(text(a,"服務條款"));
        snap(a,"consent");
        click(a,"服務條款");assertNull(containsText(a,"測試版文件"));assertNotNull(text(a,"2. 商品價格與優惠"));
        assertNotNull(containsText(a,"營運者： yaya lin"));assertNotNull(containsText(a,"2026 年 12 月 19 日"));
        click(a,"開啟網站上的使用條款");Intent terms=shadowOf(a).getNextStartedActivity();
        assertNotNull(terms);assertEquals(Intent.ACTION_VIEW,terms.getAction());assertEquals("https://savemoneykid.yayalin.com/app/terms",terms.getDataString());
        snap(a,"legal-terms");
        clickUp(exactDesc(a,"返回"));assertNotNull(text(a,"我已了解"));
        click(a,"隱私權政策");assertNull(containsText(a,"測試版文件"));assertNotNull(text(a,"1. 留在裝置上的資料與年齡設定"));
        assertNotNull(containsText(a,"會員資料中的選填生日是另一項功能"));assertNotNull(containsText(a,"App 的問題回報可不登入"));assertNotNull(text(a,"5. 資料保存與刪除"));
        click(a,"開啟網站上的隱私權政策");Intent privacy=shadowOf(a).getNextStartedActivity();
        assertNotNull(privacy);assertEquals(Intent.ACTION_VIEW,privacy.getAction());assertEquals("https://savemoneykid.yayalin.com/app/privacy",privacy.getDataString());snap(a,"legal-privacy");
        clickUp(exactDesc(a,"返回"));
        click(a,"我已了解");assertNotNull(text(a,"先確認一下年齡"));snap(a,"local-age-gate");click(a,"先略過（隱藏限齡商品）");assertNotNull(text(a,"略過剩餘題目"));skip(a);
        MainActivity b=Robolectric.buildActivity(MainActivity.class).setup().get();
        assertNull(text(b,"我已了解"));assertNotNull(text(b,"省錢屁孩"));
        b.showTab(3);assertNotNull(text(b,"設定"));assertNotNull(text(b,"個人"));assertNotNull(text(b,"資料與工具"));
        snap(b,"parity-settings-root");
        click(b,"幫助與關於");assertNotNull(containsText(b,"版本 " + BuildConfig.VERSION_NAME));
        assertNull(containsText(b,"版本 0.3.4"));clickUp(exactDesc(b,"返回"));
        click(b,"資料");snap(b,"settings-legal");
        click(b,"隱私權政策");assertNotNull(text(b,"2. 登入與你主動儲存的會員資料"));
    }
    @Test public void ageSafeModeFiltersLiveListingsAndOldCartWithoutLosingNormalItems()throws Exception{
        JSONObject restricted=new JSONObject().put("id",301).put("displayName","保 險 套 12 入").put("category","日用品").put("currentPrice",199);
        JSONObject allowed=new JSONObject().put("id",302).put("displayName","春日保溫杯").put("category","日用品").put("currentPrice",299);
        try{
            assertEquals(2,Catalog.useRemote(new JSONObject().put("products",new org.json.JSONArray().put(restricted).put(allowed)).toString()));
            MainActivity a=app();skip(a);
            a.getSharedPreferences("preview_local",0).edit().putString("cart","{\"cp301\":1,\"cp302\":1}").commit();
            MainActivity b=Robolectric.buildActivity(MainActivity.class).setup().get();b.showTab(1);
            assertNull(containsText(b,"保 險 套"));assertNotNull(containsText(b,"春日保溫杯"));
            clickUp(exactDesc(b,"購物車，1 件"));assertNull(containsText(b,"保 險 套"));assertNotNull(containsText(b,"春日保溫杯"));
            LocalAgeGate.save(b,LocalAgeGate.today().minusYears(18));b.showTab(1);assertNotNull(containsText(b,"保 險 套"));
            assertEquals(2,b.getSharedPreferences(LocalAgeGate.PREFS,0).getAll().size());
            b.showTab(3);click(b,"年齡設定");click(b,"先略過（隱藏限齡商品）");b.showTab(1);assertNull(containsText(b,"保 險 套"));
        }finally{Catalog.useDemo();}
    }
    @Test public void darkAppearanceAndMotionSettingAreLocalAppPreferences()throws Exception {
        android.app.Application application=org.robolectric.RuntimeEnvironment.getApplication();
        AppAppearance.preferences(application).edit().putString("mode","DARK").commit();
        MainActivity a=app();skip(a);a.showTab(3);click(a,"外觀與動畫");
        assertTrue(AppAppearance.dark(a));
        assertTrue(text(a,"深色").isSelected());
        ((androidx.appcompat.widget.SwitchCompat)text(a,"減少動畫效果")).setChecked(true);assertTrue(AppAppearance.reduced(a));
        snap(a,"parity-settings-dark");
        assertFalse(a.getSharedPreferences("tools",0).contains("mode"));
    }
    @Test public void appLockOpensGuardWithoutExposingLedger()throws Exception {
        android.app.Application application=org.robolectric.RuntimeEnvironment.getApplication();
        application.getSharedPreferences("local_app_lock_v1",0).edit().putBoolean("pin",true).commit();
        MainActivity a=app();
        assertNotNull(text(a,"省錢屁孩已鎖定"));assertNotNull(text(a,"用裝置螢幕鎖解鎖"));
        assertTrue((a.getWindow().getAttributes().flags&android.view.WindowManager.LayoutParams.FLAG_SECURE)!=0);
        View privateShortcut=exactDesc(a,"購物車");assertNotNull(privateShortcut);assertFalse(privateShortcut.isShown());
        snap(a,"parity-app-lock");
        click(a,"輸入 App 密碼");
        android.app.AlertDialog dialog=org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog();
        assertTrue(dialog.isShowing());
        assertTrue((dialog.getWindow().getAttributes().flags&android.view.WindowManager.LayoutParams.FLAG_SECURE)!=0);
    }
    @Test public void minimalTabsTapAndHighlightTheActiveTab(){
        MainActivity a=app();skip(a);
        String[] labels={"逛好康","記帳","設定","首頁"};
        for(String n:labels){
            View tab=find(root(a),v->v instanceof com.google.android.material.button.MaterialButton&&n.contentEquals(((TextView)v).getText()));
            assertNotNull(tab);tab.performClick();assertTrue(tab.isSelected());assertTrue(((com.google.android.material.button.MaterialButton)tab).isChecked());
            assertEquals(View.VISIBLE,((ViewGroup)tab.getParent()).getChildAt(1).getVisibility());
        }
    }
    @Test public void onboardingRankingHomeAndDealsVisuals()throws Exception{
        MainActivity a=app();snap(a,"onboarding");click(a,"想挖好康");click(a,"下一題");snap(a,"category-questions");
        click(a,"居家生活");click(a,"美妝保養");click(a,"下一題");
        click(a,"好康日曆");click(a,"下一題");click(a,"先看低價商品");click(a,"下一題");
        click(a,"醫療");click(a,"下一題");snap(a,"budget-question");
        EditText b=(EditText)exactDesc(a,"每月購物預算，台幣");assertNotNull(b);b.setText("3000");click(a,"開始逛");
        assertNotNull(text(a,"略過導覽"));snap(a,"parity-onboarding-tour");
        click(a,"下一步");assertNotNull(text(a,"滑一下就記一筆"));click(a,"略過導覽");
        assertNotNull(text(a,"你的逛法：想挖好康"));assertNotNull(text(a,"購物預算 NT$3,000 · 已記 NT$0"));
        android.content.SharedPreferences prefs=a.getSharedPreferences("preview_local",0);
        assertEquals(2,prefs.getStringSet("preferred_tags",Collections.emptySet()).size());
        assertEquals(3,prefs.getInt("featured_topic",-1));assertEquals(2,prefs.getInt("browse_preference",0));
        assertEquals("醫療",prefs.getString("quick_category",""));
        snap(a,"home");a.showTab(1);snap(a,"deals");assertNotNull(text(a,"最新收錄"));
        for(String topic:Catalog.TOPICS){click(a,topic);assertNotNull(text(a,topic.equals("好康日曆")?"點一個日期看當天的優惠。":"尚未取得網站商品資料。"));a.getOnBackPressedDispatcher().onBackPressed();}
    }
    @Test public void recordCopyAndMonthAreLocal(){
        MainActivity a=app();skip(a);click(a,"＋ 記一筆");setAmount(a,"0");click(a,"午餐");click(a,"儲存這一筆");assertNotNull(text(a,"儲存這一筆"));
        setAmount(a,"75");click(a,"儲存這一筆");assertNotNull(text(a,"NT$75"));click(a,"午餐 NT$75");
        assertNotNull(text(a,"75"));setAmount(a,"60");click(a,"飲料");click(a,"儲存這一筆");assertNotNull(text(a,"NT$135"));click(a,"看月總覽");
        assertNotNull(text(a,"NT$135"));assertNotNull(text(a,"飲料"));assertNotNull(text(a,"午餐"));
        List<Expense> records=new ExpenseStore(a.getFilesDir()).all();assertEquals(2,records.size());assertEquals(135,ExpenseStore.total(records),0);
    }
    @Test public void currentLedgerFormSavesDetailAndTime()throws Exception {
        MainActivity a=app();skip(a);click(a,"＋ 記一筆");setAmount(a,"90");click(a,"午餐");
        assertNotNull(text(a,"早餐"));assertNotNull(text(a,"投資"));
        click(a,"細分類（選填）");
        android.app.AlertDialog dialog=org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog();
        android.widget.ListView choices=dialog.getListView();
        assertEquals("便當",choices.getAdapter().getItem(1).toString());
        assertTrue(choices.performItemClick(choices.getAdapter().getView(1,null,choices),1,choices.getAdapter().getItemId(1)));
        assertNotNull(text(a,"細分類：便當"));
        View when=find(root(a),v->v.getContentDescription()!=null&&v.getContentDescription().toString().startsWith("支出時間 "));
        assertNotNull(when);assertTrue(((TextView)when).getText().toString().matches("[0-9]{2}:[0-9]{2}"));
        snap(a,"parity-ledger-current-entry");
        click(a,"儲存這一筆");
        Expense e=new ExpenseStore(a.getFilesDir()).all().get(0);
        assertEquals("午餐",e.cat);assertEquals("便當",e.subcategory);assertTrue(e.spentAt>0);
        assertEquals(e.date,java.time.Instant.ofEpochMilli(e.spentAt).atZone(SiteEvents.TAIPEI).toLocalDate().toString());
    }
    @Test public void oneHandLedgerTapAndOutsideCancel()throws Exception {
        MainActivity a=app();skip(a);a.showTab(2);
        assertNotNull(text(a,"滑一下，記一筆"));
        EditText amount=(EditText)exactDesc(a,"手勢記帳金額，台幣整數");
        amount.setText("68");snap(a,"parity-quick-entry");
        View dial=exactDesc(a,"十位 6");assertNotNull(dial);
        long dialDown=android.os.SystemClock.uptimeMillis();
        android.view.MotionEvent dialTouch=android.view.MotionEvent.obtain(dialDown,dialDown,0,dial.getWidth()/2f,dial.getHeight()/2f,0);
        assertTrue(dial.dispatchTouchEvent(dialTouch));dialTouch.recycle();
        snap(a,"parity-quick-digit-fan");
        dialTouch=android.view.MotionEvent.obtain(dialDown,dialDown+10,3,0,0,0);dial.dispatchTouchEvent(dialTouch);dialTouch.recycle();
        assertEquals("68",amount.getText().toString());
        View chip=exactDesc(a,"手勢記帳 午餐");assertNotNull(chip);
        long down=android.os.SystemClock.uptimeMillis();float x=chip.getWidth()/2f,y=chip.getHeight()/2f;
        android.view.MotionEvent event=android.view.MotionEvent.obtain(down,down,0,x,y,0);assertTrue(chip.dispatchTouchEvent(event));event.recycle();
        RadialEntryFan fan=(RadialEntryFan)find(root(a),v->v instanceof RadialEntryFan);assertNotNull(fan);assertEquals(View.VISIBLE,fan.getVisibility());
        snap(a,"parity-quick-category-fan");
        event=android.view.MotionEvent.obtain(down,down+10,2,x-1200,y,0);chip.dispatchTouchEvent(event);event.recycle();
        event=android.view.MotionEvent.obtain(down,down+20,1,x-1200,y,0);chip.dispatchTouchEvent(event);event.recycle();
        assertTrue(new ExpenseStore(a.getFilesDir()).all().isEmpty());
        clickUp(chip);assertEquals(1,new ExpenseStore(a.getFilesDir()).all().size());
        assertNotNull(text(a,"已存 NT$68 · 午餐"));
    }
    public static class MemberPreviewActivity extends MainActivity {
        int proofCount;
        final java.util.concurrent.atomic.AtomicInteger profilePuts=new java.util.concurrent.atomic.AtomicInteger(), deletionPosts=new java.util.concurrent.atomic.AtomicInteger(), deletionDeletes=new java.util.concurrent.atomic.AtomicInteger();
        private boolean pending;
        @Override String memberAudience(){return MemberRepositoryTest.AUDIENCE;}
        @Override GoogleAccountPicker createGooglePicker(){return new GoogleAccountPicker(){
            @Override void request(android.app.Activity activity,String audience,String nonce,android.os.CancellationSignal cancel,Callback callback){
                proofCount++;try{callback.finish(MemberRepositoryTest.proof("fixture_subject",nonce,audience),null);}catch(Exception ignored){callback.finish(null,"test_error");}
            }
            @Override void clear(android.content.Context context){}
        };}
        @Override MemberRepository createMemberRepository(){
            return new MemberRepository(memberAudience(),(verb,path,payload,bearer,key)->{
                if(path.equals(MemberRepository.CHALLENGE))return MemberRepositoryTest.challenge();
                if(path.equals(MemberRepository.EXCHANGE))return MemberRepositoryTest.session();
                assertEquals("synthetic-session",bearer);assertNull(key);
                if(path.equals(MemberRepository.PROFILE)){
                    if("PUT".equals(verb))profilePuts.incrementAndGet();
                    return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"revision\":"+(4+profilePuts.get())+",\"profile\":{\"gender\":null,\"birthDate\":\"2000-02-29\",\"occupation\":\"student\"}}");
                }
                if(path.equals(MemberRepository.DELETION)){
                    if("POST".equals(verb)){
                        if(deletionPosts.incrementAndGet()==1)return FeedbackRepositoryTest.fixture(403,"{\"error\":\"reauth_required\"}");
                        pending=true;
                    }
                    if("DELETE".equals(verb)){deletionDeletes.incrementAndGet();pending=false;}
                    if(pending)return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"pending\",\"requestId\":\"test-request\",\"requestedAt\":\"2026-12-18T16:00:00Z\",\"scheduledFor\":\"2027-01-17T16:00:00Z\"}");
                    return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"none\"}");
                }
                throw new AssertionError(path);
            },()->MemberRepositoryTest.NOW);
        }
    }
    @Test public void memberAppCanEditAndDeliberatelyRequestOrCancelDeletionWithReauthentication()throws Exception{
        org.robolectric.RuntimeEnvironment.getApplication().getSharedPreferences("preview_local",0).edit().putInt("legal_version",2).commit();
        MemberPreviewActivity a=Robolectric.buildActivity(MemberPreviewActivity.class).setup().get();
        click(a,"先略過（隱藏限齡商品）");click(a,"先不登入，直接開始");skip(a);a.showTab(3);click(a,"帳號");click(a,"使用 Google 登入");
        flushUiUntil(()->text(a,"基本資料")!=null);assertEquals(1,a.proofCount);
        click(a,"基本資料");flushUiUntil(()->text(a,"儲存基本資料")!=null);assertNotNull(text(a,"2000-02-29"));
        snap(a,"parity-member-profile");assertEquals(0,a.profilePuts.get());click(a,"儲存基本資料");
        flushUiUntil(()->text(a,"基本資料已儲存。")!=null);assertEquals(1,a.profilePuts.get());
        clickUp(exactDesc(a,"返回"));click(a,"申請刪除帳號");flushUiUntil(()->text(a,"重新查詢")!=null&&text(a,"申請刪除帳號")!=null);click(a,"申請刪除帳號");
        org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"重新驗證 Google 帳號")!=null);assertEquals(1,a.deletionPosts.get());
        click(a,"重新驗證 Google 帳號");flushUiUntil(()->text(a,"申請刪除帳號")!=null&&text(a,"重新查詢")!=null);
        assertEquals(2,a.proofCount);assertEquals(1,a.deletionPosts.get());
        click(a,"申請刪除帳號");org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"取消刪除申請")!=null);snap(a,"parity-member-deletion");
        click(a,"取消刪除申請");org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"已取消刪除申請。")!=null);assertEquals(1,a.deletionDeletes.get());
    }
    public static class ReviewPreviewActivity extends MainActivity {
        final java.util.concurrent.atomic.AtomicInteger logins=new java.util.concurrent.atomic.AtomicInteger(),deletions=new java.util.concurrent.atomic.AtomicInteger();
        private boolean pending;
        @Override boolean reviewConfigured(){return true;}
        @Override String memberAudience(){return MemberRepositoryTest.AUDIENCE;}
        @Override MemberRepository createMemberRepository(){
            return new MemberRepository(memberAudience(),(verb,path,body,bearer,key)->{
                if(path.equals(MemberRepository.REVIEW_SESSION)){
                    if("DELETE".equals(verb))return FeedbackRepositoryTest.fixture(204,"");
                    int step=logins.incrementAndGet();
                    if(step==1)assertNull(bearer);else assertEquals("review-token-1",bearer);
                    return MemberRepositoryTest.reviewSession("ui-fixture","review-token-"+step,MemberRepositoryTest.NOW);
                }
                if(path.equals(MemberRepository.REVIEW_PROFILE)){
                    assertEquals("review-token-1",bearer);
                    return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"revision\":"+("PUT".equals(verb)?1:0)+",\"profile\":{\"gender\":null,\"birthDate\":null,\"occupation\":null}}");
                }
                if(path.equals(MemberRepository.REVIEW_DELETION)){
                    if("POST".equals(verb)){
                        if(deletions.incrementAndGet()==1)return FeedbackRepositoryTest.fixture(403,"{\"error\":\"reauth_required\"}");
                        assertEquals("review-token-2",bearer);pending=true;
                    }
                    if("DELETE".equals(verb)){assertEquals("review-token-2",bearer);pending=false;}
                    if(pending)return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"pending\",\"requestId\":\"ui-request\",\"requestedAt\":\"2026-12-18T16:00:00Z\",\"scheduledFor\":\"2027-01-17T16:00:00Z\"}");
                    return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"none\"}");
                }
                throw new AssertionError("Review touched a non-review route: "+path);
            },()->MemberRepositoryTest.NOW);
        }
    }
    private static void submitReviewerDialog(android.app.AlertDialog dialog){
        View root=dialog.getWindow().getDecorView();
        EditText name=(EditText)find(root,v->v instanceof EditText&&"審查帳號".equals(v.getContentDescription()));
        EditText pass=(EditText)find(root,v->v instanceof EditText&&"審查密碼".equals(v.getContentDescription()));
        assertNotNull(name);assertNotNull(pass);assertFalse(pass.isSaveEnabled());assertEquals(View.IMPORTANT_FOR_AUTOFILL_NO,pass.getImportantForAutofill());
        assertTrue((dialog.getWindow().getAttributes().flags&android.view.WindowManager.LayoutParams.FLAG_SECURE)!=0);
        name.setText("fixture-review");pass.setText("fixture-not-real");
        clickUp(find(root,v->v instanceof TextView&&"登入".contentEquals(((TextView)v).getText())));
    }
    @Test public void reviewLoginUsesIndependentAccountAndExercisesDeletion()throws Exception{
        org.robolectric.RuntimeEnvironment.getApplication().getSharedPreferences("preview_local",0).edit().putInt("legal_version",2).commit();
        ReviewPreviewActivity a=Robolectric.buildActivity(ReviewPreviewActivity.class).setup().get();
        click(a,"先略過（隱藏限齡商品）");assertNotNull(text(a,"使用 Google 登入"));assertNotNull(text(a,"省錢屁孩"));
        snap(a,"reviewer-login-entry");click(a,"審查用登入");
        android.app.AlertDialog dialog=org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog();
        Bitmap proof=VisualRenderTest.render(dialog.getWindow().getDecorView(),700,750);VisualRenderTest.savePng(proof,"preview-reviewer-login-dialog.png");proof.recycle();
        submitReviewerDialog(dialog);
        flushUiUntil(()->text(a,"略過剩餘題目")!=null);skip(a);a.showTab(3);click(a,"帳號");
        assertNotNull(text(a,"審查用帳號"));assertNotNull(containsText(a,"不會存入正式會員帳號"));
        click(a,"基本資料");flushUiUntil(()->text(a,"儲存基本資料")!=null);click(a,"儲存基本資料");flushUiUntil(()->text(a,"基本資料已儲存。")!=null);
        clickUp(exactDesc(a,"返回"));click(a,"申請刪除帳號");flushUiUntil(()->text(a,"重新查詢")!=null&&text(a,"申請刪除帳號")!=null);
        assertNull(text(a,"在網站管理刪除帳號"));click(a,"申請刪除帳號");
        org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"重新驗證審查帳號")!=null);assertEquals(1,a.deletions.get());assertNull(text(a,"重新驗證 Google 帳號"));
        click(a,"重新驗證審查帳號");submitReviewerDialog(org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog());
        flushUiUntil(()->text(a,"申請刪除帳號")!=null&&text(a,"重新查詢")!=null);assertEquals(2,a.logins.get());assertEquals(1,a.deletions.get());
        click(a,"申請刪除帳號");org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"取消刪除申請")!=null);snap(a,"reviewer-delete-pending");
        click(a,"取消刪除申請");org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog().getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"已取消刪除申請。")!=null);
    }
    public static class FeedbackPreviewActivity extends MainActivity {
        final java.util.concurrent.atomic.AtomicInteger calls=new java.util.concurrent.atomic.AtomicInteger();
        @Override FeedbackRepository createFeedbackRepository(){
            return new FeedbackRepository(new FeedbackRepositoryTest.Memory(),(method,path,raw,bearer,key)->{
                calls.incrementAndGet();
                if("POST".equals(method))return FeedbackRepositoryTest.fixture(201,"{\"id\":\"fixture_report\",\"receiptToken\":\"synthetic-receipt\"}");
                return FeedbackRepositoryTest.fixture(200,"{\"id\":\"fixture_report\",\"replies\":[{\"content\":\"已收到測試回報\"}]}");
            });
        }
    }
    private static void flushUiUntil(java.util.function.BooleanSupplier predicate)throws Exception{
        long deadline=System.nanoTime()+3_000_000_000L;
        while(!predicate.getAsBoolean()&&System.nanoTime()<deadline){shadowOf(Looper.getMainLooper()).idle();Thread.sleep(10);}
        assertTrue(predicate.getAsBoolean());
    }
    @Test public void feedbackOnlySendsAfterReviewAndCanReadItsOwnReply()throws Exception{
        org.robolectric.RuntimeEnvironment.getApplication().getSharedPreferences("preview_local",0).edit().putInt("legal_version",2).commit();
        FeedbackPreviewActivity a=Robolectric.buildActivity(FeedbackPreviewActivity.class).setup().get();skip(a);a.showTab(3);
        click(a,"幫助與關於");click(a,"問題回報");
        flushUiUntil(()->exactDesc(a,"問題描述")!=null);
        EditText editor=(EditText)exactDesc(a,"問題描述");editor.setText("這是測試回報，不包含任何帳目。");
        snap(a,"parity-feedback-form");click(a,"預覽並送出");assertEquals(0,a.calls.get());
        android.app.AlertDialog confirm=org.robolectric.shadows.ShadowAlertDialog.getLatestAlertDialog();assertTrue(confirm.isShowing());
        shadowOf(Looper.getMainLooper()).idle();
        Bitmap proof=VisualRenderTest.render(confirm.getWindow().getDecorView(),700,850);VisualRenderTest.savePng(proof,"preview-parity-feedback-confirm.png");proof.recycle();
        confirm.getButton(android.app.AlertDialog.BUTTON_POSITIVE).performClick();
        flushUiUntil(()->text(a,"回報已送出。可在下方查看回覆。")!=null);assertEquals(1,a.calls.get());
        click(a,"查看回覆");flushUiUntil(()->text(a,"已收到測試回報")!=null);assertEquals(2,a.calls.get());
    }
    public static class ReceiptPreviewActivity extends MainActivity {
        ReceiptLiveCamera.Listener result;int closes;
        @Override Runnable startReceiptPreview(android.view.TextureView preview,ReceiptLiveCamera.Listener listener){
            result=listener;
            return ()->closes++;
        }
    }
    @Test public void cameraPermissionDenialLeavesAlbumAvailable(){
        MainActivity a=app();skip(a);a.showTab(2);click(a,"掃描紙本發票");click(a,"一次掃兩個 QR Code");
        a.onRequestPermissionsResult(1006,new String[]{android.Manifest.permission.CAMERA},new int[]{android.content.pm.PackageManager.PERMISSION_DENIED});
        assertNotNull(containsText(a,"未開放相機權限"));assertNotNull(text(a,"從相簿選發票"));
        assertTrue(new ExpenseStore(a.getFilesDir()).all().isEmpty());
    }
    @Test public void cameraSheetTransitionsToReviewWithoutPosting()throws Exception {
        android.app.Application application=org.robolectric.RuntimeEnvironment.getApplication();
        application.getSharedPreferences("preview_local",0).edit().putInt("legal_version",2).commit();
        shadowOf(application).grantPermissions(android.Manifest.permission.CAMERA);
        ReceiptPreviewActivity a=Robolectric.buildActivity(ReceiptPreviewActivity.class).setup().get();skip(a);a.showTab(2);
        click(a,"掃描紙本發票");click(a,"一次掃兩個 QR Code");assertNotNull(a.result);
        a.result.previewReady();
        android.app.Dialog sheet=org.robolectric.shadows.ShadowDialog.getLatestDialog();assertTrue(sheet.isShowing());
        Bitmap camera=VisualRenderTest.render(sheet.getWindow().getDecorView(),760,1130);
        VisualRenderTest.savePng(camera,"preview-parity-receipt-camera.png");camera.recycle();
        org.json.JSONObject q=ReceiptQrTest.examples().getJSONObject(1);
        a.result.complete(ReceiptQr.parse(q.getString("left"),q.getString("right")));
        assertFalse(sheet.isShowing());
        shadowOf(Looper.getMainLooper()).idle();assertEquals(1,a.closes);
        assertNotNull(text(a,"發票總額"));assertNotNull(text(a,"確認入帳 NT$340"));
        assertTrue(new ExpenseStore(a.getFilesDir()).all().isEmpty());
    }
    @Test public void recapNavigatesAndExportsOnlyTheChosenCard()throws Exception {
        MainActivity a=app();skip(a);a.showTab(2);
        String today=java.time.LocalDate.now(SiteEvents.TAIPEI).toString();
        Expense e=new Expense(1,today,90,"午餐","測試備註不應公開",1);e.subcategory="便當";
        assertTrue(new ExpenseStore(a.getFilesDir()).put(e));
        // Reload the ledger once after writing the fixture to local storage.
        a=app();a.showTab(2);click(a,"查看每週回顧");
        ReviewPlayer player=(ReviewPlayer)find(root(a),v->v instanceof ReviewPlayer);
        assertNotNull(player);assertEquals("每週回顧",player.page().headline);
        assertNotNull(text(a,"分享完整影片"));
        snap(a,"parity-recap-cover");
        click(a,"下一段");assertEquals("記了 1 筆帳",player.page().headline);
        click(a,"下一段");assertEquals("NT$90",player.page().headline);
        snap(a,"parity-recap-total");
        for(ReviewStory.Page page:player.pages())assertFalse((page.label+page.headline+page.sub).contains(e.note));
        java.io.File file=ReviewExport.image(a,player.page());
        Bitmap bmp=android.graphics.BitmapFactory.decodeFile(file.getAbsolutePath());
        assertEquals(1080,bmp.getWidth());assertEquals(1920,bmp.getHeight());bmp.recycle();
        Intent chooser=ReviewExport.chooser(a,file,"image/png","分享回顧");
        assertEquals(Intent.ACTION_CHOOSER,chooser.getAction());
        Intent outgoing=chooser.getParcelableExtra(Intent.EXTRA_INTENT);
        assertEquals("image/png",outgoing.getType());assertNull(outgoing.getComponent());
        assertTrue((outgoing.getFlags()&Intent.FLAG_GRANT_READ_URI_PERMISSION)!=0);
        assertFalse((outgoing.getFlags()&Intent.FLAG_GRANT_WRITE_URI_PERMISSION)!=0);
        assertTrue(file.delete());
    }
    @Test public void currentLedgerRendersWeekMonthYearWithAccessibleChart()throws Exception {
        MainActivity a=app();skip(a);click(a,"＋ 記一筆");setAmount(a,"125");click(a,"午餐");click(a,"儲存這一筆");
        click(a,"看月總覽");assertNotNull(text(a,"每日支出"));
        click(a,"年");assertNotNull(text(a,"每月支出"));
        assertNotNull(find(root(a),v->v.getContentDescription()!=null&&v.getContentDescription().toString().startsWith("支出長條圖，")));
        snap(a,"parity-ledger-year");
        click(a,"週");assertNotNull(text(a,"每日支出"));
        snap(a,"parity-ledger-week");
    }
    @Test public void searchCartPersistenceAndVisuals()throws Exception{
        MainActivity a=app();skip(a);clickUp(exactDesc(a,"搜尋商品"));shadowOf(Looper.getMainLooper()).idle();
        EditText search=(EditText)find(root(a),v->v instanceof EditText);assertNotNull(search);assertTrue(search.hasFocus());
        snap(a,"search");search.setText("不可能有的商品");assertNotNull(text(a,"找不到符合的商品"));
        search.setText("隨行杯");String title=Catalog.byId("demo-3").name;click(a,title);snap(a,"detail");
        click(a,"加入購物車");click(a,"加入購物車");clickUp(exactDesc(a,"購物車，2 件"));
        assertNotNull(text(a,"NT$816"));snap(a,"cart");
        clickUp(exactDesc(a,"減少 "+title+" 數量"));assertNotNull(text(a,"NT$408"));
        MainActivity relaunch=app();clickUp(exactDesc(relaunch,"購物車，1 件"));assertNotNull(text(relaunch,"NT$408"));
        clickUp(exactDesc(relaunch,"移除 "+title));assertNotNull(text(relaunch,"購物車是空的"));
        clickUp(exactDesc(relaunch,"搜尋商品"));assertNotNull(text(relaunch,"隨行杯"));click(relaunch,"清除");assertNull(text(relaunch,"隨行杯"));
    }
    @Test public void cartSwipeRequiresALeftwardThresholdAndKeepsAPersistentEmptyCart() throws Exception {
        MainActivity a=app();skip(a);openProductByName(a,Catalog.byId("demo-3").name);
        click(a,"加入購物車");clickUp(exactDesc(a,"購物車，1 件"));snap(a,"cart-swipe-ready");
        SwipeRemoveRow row=(SwipeRemoveRow)find(root(a),v->v instanceof SwipeRemoveRow);assertNotNull(row);
        float d=a.getResources().getDisplayMetrics().density;float x=row.getWidth()-90*d,y=27*d;
        touch(row,MotionEvent.ACTION_DOWN,x,y);touch(row,MotionEvent.ACTION_MOVE,x-36*d,y+2*d);
        assertTrue(row.getChildAt(1).getTranslationX()<0);touch(row,MotionEvent.ACTION_UP,x-36*d,y+2*d);
        assertEquals(0,row.getChildAt(1).getTranslationX(),.01);assertNull(text(a,"購物車是空的"));
        touch(row,MotionEvent.ACTION_DOWN,x,y);touch(row,MotionEvent.ACTION_MOVE,x-10*d,y+75*d);
        touch(row,MotionEvent.ACTION_MOVE,x-110*d,y+80*d);touch(row,MotionEvent.ACTION_UP,x-110*d,y+80*d);
        assertNull(text(a,"購物車是空的"));
        touch(row,MotionEvent.ACTION_DOWN,x,y);touch(row,MotionEvent.ACTION_MOVE,x-110*d,y+2*d);
        snap(a,"cart-swipe-reveal");touch(row,MotionEvent.ACTION_CANCEL,x-110*d,y+2*d);assertNull(text(a,"購物車是空的"));
        touch(row,MotionEvent.ACTION_DOWN,x,y);touch(row,MotionEvent.ACTION_MOVE,x-106*d,y+2*d);
        touch(row,MotionEvent.ACTION_UP,x-106*d,y+2*d);assertNotNull(text(a,"購物車是空的"));
        MainActivity b=app();skip(b);clickUp(exactDesc(b,"購物車"));assertNotNull(text(b,"購物車是空的"));
        assertNotNull(text(b,"降價通知"));
    }
    private static void touch(View row,int action,float x,float y){
        long now=android.os.SystemClock.uptimeMillis();MotionEvent event=MotionEvent.obtain(now,now,action,x,y,0);
        try{row.dispatchTouchEvent(event);}finally{event.recycle();}
    }
    @Test public void detailPagesDoNotRepeatAndEnd()throws Exception{
        MainActivity a=app();skip(a);Catalog.Product pr=Catalog.byId("demo-3");openProductByName(a,pr.name);
        ScrollView sc=(ScrollView)find(root(a),v->v instanceof ScrollView);assertNotNull(sc);
        for(int i=0;i<12;i++){Bitmap b=VisualRenderTest.render(root(a),780,1680);b.recycle();sc.fullScroll(View.FOCUS_DOWN);shadowOf(Looper.getMainLooper()).idleFor(java.time.Duration.ofMillis(650));}
        assertNotNull(text(a,"範例推薦已看完，沒有重複商品。"));
        for(Catalog.Product product:Catalog.recommendations(pr,"")){
            String desc=product.name+"，範例價 "+MainActivity.money(product.price);
            assertEquals(desc,1,matches(root(a),desc));
        }
        assertEquals(0,matches(root(a),pr.name+"，範例價 "+MainActivity.money(pr.price)));
    }
    static int matches(View v,String s){int n=s.equals(v.getContentDescription())?1:0;if(v instanceof ViewGroup){ViewGroup g=(ViewGroup)v;for(int i=0;i<g.getChildCount();i++) n+=matches(g.getChildAt(i),s);}return n;}
    @Test public void widgetRendersSavedBarcodeAndDoesNotActAsShortcut()throws Exception{
        MainActivity a=Robolectric.buildActivity(MainActivity.class,new Intent().setAction(CarrierWidget.LEGACY_OPEN)).setup().get();
        click(a,"我已了解");
        assertNotNull(text(a,"手機條碼載具"));assertFalse(a.getSharedPreferences("preview_local",0).getBoolean("onboarded",false));
        a.getSharedPreferences("tools",0).edit().putString("carrier","/AB1.2+3").commit();a.showTab(3);click(a,"手機載具");snap(a,"carrier");
        a.showTab(0);assertNotNull(text(a,"先確認一下年齡"));click(a,"先略過（隱藏限齡商品）");assertNotNull(text(a,"略過剩餘題目"));skip(a);a.showTab(3);click(a,"手機載具");
        View disabled=CarrierWidget.view(a,23).apply(a.getApplicationContext(),null);
        assertEquals(View.GONE,disabled.findViewById(R.id.widget_barcode_image).getVisibility());
        a.getSharedPreferences("tools",0).edit().putBoolean(CarrierWidget.ENABLED,true).commit();
        View w=CarrierWidget.view(a,23).apply(a.getApplicationContext(),null);
        assertEquals(View.VISIBLE,w.findViewById(R.id.widget_barcode_image).getVisibility());
        assertFalse(w.isClickable());assertFalse(w.findViewById(R.id.widget_barcode_image).isClickable());
        assertNull(find(w,v->v instanceof TextView));
        Bitmap shown=VisualRenderTest.render(w,500,143);VisualRenderTest.savePng(shown,"preview-widget-compact.png");
        assertEquals("/AB1.2+3",VisualRenderTest.decodeCode128(shown));shown.recycle();
        Bitmap minimum=Code128View.barcodeBitmap("/ABC1234",174,48);
        assertEquals("/ABC1234",VisualRenderTest.decodeCode128(minimum));minimum.recycle();
        android.os.Bundle narrow=new android.os.Bundle();narrow.putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,135);
        View smaller=CarrierWidget.view(a,narrow).apply(a.getApplicationContext(),null);assertEquals(View.GONE,smaller.findViewById(R.id.widget_barcode_image).getVisibility());
        android.os.Bundle large=new android.os.Bundle();large.putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,250);large.putInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,155);
        View largeBrand=CarrierWidget.view(a,large).apply(a.getApplicationContext(),null);
        Bitmap brandBmp=VisualRenderTest.render(largeBrand,500,298);VisualRenderTest.savePng(brandBmp,"preview-widget-brand.png");brandBmp.recycle();
        Bitmap tools=VisualRenderTest.render(root(a),780,1680);tools.recycle();
        ScrollView sheet=(ScrollView)find(root(a),v->v instanceof ScrollView);View subtitle=text(a,"桌面小工具外觀");assertNotNull(subtitle);
        android.graphics.Rect rect=new android.graphics.Rect(0,0,subtitle.getWidth(),subtitle.getHeight());sheet.offsetDescendantRectToMyCoords(subtitle,rect);sheet.scrollTo(0,Math.max(0,rect.top-70));snap(a,"widget-editor");
        Bitmap photo=Bitmap.createBitmap(640,380,Bitmap.Config.ARGB_8888);
        android.graphics.Canvas canvas=new android.graphics.Canvas(photo);canvas.drawColor(0xFFEABFB0);
        android.graphics.Paint ink=new android.graphics.Paint(1);ink.setColor(0xFFB65954);canvas.drawCircle(485,110,90,ink);
        ink.setColor(0xFF8F5260);android.graphics.Path mountains=new android.graphics.Path();mountains.moveTo(0,380);mountains.lineTo(200,65);mountains.lineTo(450,380);mountains.close();canvas.drawPath(mountains,ink);
        ink.setColor(0xFFD27253);mountains.reset();mountains.moveTo(160,380);mountains.lineTo(447,158);mountains.lineTo(640,380);mountains.close();canvas.drawPath(mountains,ink);
        try(java.io.FileOutputStream output=new java.io.FileOutputStream(CarrierWidget.photoFile(a))){photo.compress(Bitmap.CompressFormat.JPEG,90,output);}photo.recycle();
        View withPhoto=CarrierWidget.view(a,large).apply(a.getApplicationContext(),null);
        assertEquals(View.VISIBLE,withPhoto.findViewById(R.id.widget_backdrop).getVisibility());
        Bitmap withPhotoBmp=VisualRenderTest.render(withPhoto,500,298);VisualRenderTest.savePng(withPhotoBmp,"preview-widget-custom-photo.png");
        Bitmap lower=Bitmap.createBitmap(withPhotoBmp,0,170,500,120);assertEquals("/AB1.2+3",VisualRenderTest.decodeCode128(lower));lower.recycle();withPhotoBmp.recycle();
        click(a,"深色款");assertEquals(CarrierWidget.Skin.DARK,CarrierWidget.skin(a));
        View dark=CarrierWidget.view(a,large).apply(a.getApplicationContext(),null);
        Bitmap darkBmp=VisualRenderTest.render(dark,500,298);VisualRenderTest.savePng(darkBmp,"preview-widget-dark.png");
        lower=Bitmap.createBitmap(darkBmp,0,170,500,120);assertEquals("/AB1.2+3",VisualRenderTest.decodeCode128(lower));lower.recycle();darkBmp.recycle();
        assertTrue(CarrierWidget.photoFile(a).delete());click(a,"照片底圖");assertEquals(CarrierWidget.Skin.PHOTO,CarrierWidget.skin(a));
        View scenery=CarrierWidget.view(a,large).apply(a.getApplicationContext(),null);
        Bitmap sceneryBmp=VisualRenderTest.render(scenery,500,298);VisualRenderTest.savePng(sceneryBmp,"preview-widget-scenery.png");
        lower=Bitmap.createBitmap(sceneryBmp,0,170,500,120);assertEquals("/AB1.2+3",VisualRenderTest.decodeCode128(lower));lower.recycle();sceneryBmp.recycle();
        a.getSharedPreferences("tools",0).edit().remove("carrier").apply();
        View cleared=CarrierWidget.view(a,23).apply(a.getApplicationContext(),null);assertEquals(View.GONE,cleared.findViewById(R.id.widget_barcode_image).getVisibility());
    }
    @Test public void shareUsesOnlyTheSiteProductLink()throws Exception {
        MainActivity a=app();skip(a);
        try {
            assertEquals(2,Catalog.useRemote(FIXTURE.replace("\"id\":1,","\"id\":1,\"slug\":\"tea-1\",")));
            a.showTab(1); click(a,"測試綠茶"); click(a,"分享好康");
            Intent chooser=shadowOf(a).getNextStartedActivity(); assertNotNull(chooser);
            Intent share=chooser.getParcelableExtra(Intent.EXTRA_INTENT); assertNotNull(share);
            assertEquals("text/plain",share.getType());
            assertEquals("https://savemoneykid.yayalin.com/products/tea-1",share.getStringExtra(Intent.EXTRA_TEXT));
            assertNull(share.getParcelableExtra(Intent.EXTRA_STREAM));
            assertNull(Catalog.byId("cp2").pageSlug);
            assertEquals("https://aff.example/2",Catalog.byId("cp2").shareUrl());
        } finally { Catalog.useDemo(); }
    }
    @Test public void coldOfflineCatalogDoesNotShowSampleProducts() {
        Catalog.resetPublicCache();
        MainActivity a=app();skip(a);
        assertNull(Catalog.byId("demo-3"));
        assertNotNull(text(a,"尚未取得商品資料，連網後會同步。"));
        a.showTab(1);
        click(a,"歷史低點");
        assertNotNull(text(a,"尚未取得網站商品資料。"));
        assertNull(text(a,"以下是範例內容，不是可領取的優惠。"));
    }
    @Test public void liveProductTopicsSeparateDiscountAndHistoryLow() {
        MainActivity a=app();skip(a);
        assertEquals(2,Catalog.useRemote(FIXTURE));
        a.showTab(1);
        click(a,"降價排行"); assertNotNull(text(a,"測試綠茶")); assertNull(text(a,"測試咖啡"));
        a.getOnBackPressedDispatcher().onBackPressed();
        click(a,"歷史低點"); assertNotNull(text(a,"測試咖啡")); assertNull(text(a,"測試綠茶"));
    }
    @Test public void websiteCalendarUsesOnlyValidatedOffersAndPreservesSelectedDay() throws Exception {
        java.time.LocalDate day = java.time.LocalDate.now(SiteEvents.TAIPEI);
        String payload = "{\"events\":[{\"id\":1,\"badge\":\"優惠碼\",\"eventDate\":\""+day+"\",\"title\":\"測試網站優惠\",\"summary\":\"示範優惠說明\",\"content\":\"檔期：示範\\n適用條件\\n來源：https://example.invalid/official\"}]}";
        android.content.Context ctx=org.robolectric.RuntimeEnvironment.getApplication();
        java.nio.file.Files.write(new java.io.File(ctx.getFilesDir(),"public-events-v1.json").toPath(),payload.getBytes(java.nio.charset.StandardCharsets.UTF_8));
        MainActivity a=app();skip(a);a.showTab(1); click(a,"好康日曆");
        clickUp(exactDesc(a,day.getDayOfMonth()+" 日，有 1 個優惠活動"));
        assertNotNull(text(a,day.getDayOfMonth()+" 日的優惠"));
        assertNull(text(a,"以下是範例內容，不是可領取的優惠。"));
        snap(a,"parity-offer-calendar");
        click(a,"測試網站優惠"); assertNotNull(text(a,"示範優惠說明")); assertNotNull(text(a,"查看原始公告"));
        snap(a,"parity-offer-detail");
        a.getOnBackPressedDispatcher().onBackPressed(); assertNotNull(text(a,day.getDayOfMonth()+" 日的優惠"));
    }
    @Test public void targetPriceIsLocalAndOnlyNamedTestNotifies()throws Exception{
        MainActivity a=app();skip(a);String title=Catalog.byId("demo-3").name;openProductByName(a,title);
        View purchase=text(a,"購買");assertNotNull(purchase);assertFalse(purchase.isEnabled());snap(a,"buy-button");
        EditText input=(EditText)exactDesc(a,"目標價，台幣");assertNotNull(input);assertNotNull(text(a,"範例建議價 NT$408"));
        click(a,"帶入建議價");assertEquals("408",input.getText().toString());
        assertEquals(0,a.getSharedPreferences("local_target_prices",0).getInt("demo-3",0));
        input.setText("0");click(a,"儲存目標價");assertNotNull(input.getError());
        input.setText("350");assertNull(input.getError());ScrollView sc=(ScrollView)find(root(a),v->v instanceof ScrollView);sc.scrollTo(0,900);snap(a,"inline-target");
        click(a,"儲存目標價");
        assertEquals(350,a.getSharedPreferences("local_target_prices",0).getInt("demo-3",0));
        android.app.NotificationManager manager=a.getSystemService(android.app.NotificationManager.class);
        assertEquals(0,manager.getActiveNotifications().length);
        a.showTab(3);click(a,"通知");click(a,"到價提醒 · 本機試設");assertNotNull(text(a,"目標價 NT$350 · 實價未啟用"));snap(a,"alerts");
        shadowOf((android.app.Application)a.getApplicationContext()).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS);
        click(a,"發送一則測試通知");assertEquals(1,manager.getActiveNotifications().length);
        assertTrue(manager.getActiveNotifications()[0].getNotification().extras.getCharSequence(android.app.Notification.EXTRA_TITLE).toString().contains("本機測試"));
    }
    @Test public void remoteCatalogCartUsesLiveLabelsWithoutDemoTargetControl() throws Exception {
        MainActivity a=app();skip(a);
        assertEquals(2,Catalog.useRemote(FIXTURE));
        a.showTab(1);click(a,"測試綠茶");click(a,"加入購物車");click(a,"加入購物車");
        clickUp(exactDesc(a,"購物車，2 件"));
        assertNotNull(text(a,"購物車只存本機，金額是酷澎同步價，不會向商家下單。"));
        assertNotNull(text(a,"小計"));assertNotNull(text(a,"NT$50"));assertNotNull(containsText(a,"酷澎單價"));
        assertNotNull(text(a,"降價通知"));assertNotNull(text(a,"左滑商品可以移除。"));
        assertNull(containsText(a,"範例"));assertNull(containsText(a,"試設"));assertNull(containsText(a,"商家結帳尚未開放"));
        snap(a,"remote-branch-cart-fixture");
        click(a,"測試綠茶");assertNotNull(text(a,"前往購買"));
    }
    @Test public void homeUsesRankedPublicProductsAndUpcomingWebsiteEvents() throws Exception {
        java.time.LocalDate today=java.time.LocalDate.now(SiteEvents.TAIPEI);
        String payload="{\"events\":[{\"id\":1,\"title\":\"已過期檔期\",\"eventDate\":\""+today.minusDays(2)+"\"},{\"id\":2,\"title\":\"測試近期檔期\",\"eventDate\":\""+today.plusDays(1)+"\"}]}";
        android.content.Context ctx=org.robolectric.RuntimeEnvironment.getApplication();
        java.nio.file.Files.write(new java.io.File(ctx.getFilesDir(),"public-events-v1.json").toPath(),payload.getBytes(java.nio.charset.StandardCharsets.UTF_8));
        MainActivity a=app();skip(a);assertEquals(2,Catalog.useRemote(FIXTURE));a.showTab(0);
        assertNotNull(text(a,"省錢選品"));assertNotNull(text(a,"降價排行"));assertNotNull(text(a,"近期檔期"));
        assertNotNull(text(a,"測試近期檔期"));assertNull(text(a,"已過期檔期"));
        assertEquals("cp1",RecommendationPolicy.homeDrops(Catalog.ALL).get(0).id);
        assertEquals(1,RecommendationPolicy.homeDrops(Catalog.ALL).size());
        ScrollView sc=(ScrollView)find(root(a),v->v instanceof ScrollView);snap(a,"home-parity-top");
        sc.fullScroll(View.FOCUS_DOWN);snap(a,"home-parity-offers");
        click(a,"看好康日曆");assertNotNull(text(a,"點一個日期看當天的優惠。"));
    }
    @Test public void catalogFilterAndOrder(){
        assertEquals(30,Catalog.ALL.size());assertEquals(30,new HashSet<>(Catalog.ALL.stream().map(p->p.id).collect(java.util.stream.Collectors.toList())).size());
        List<Catalog.Product> filtered=Catalog.select("杯",1,1,false);assertTrue(filtered.size()>=2);assertTrue(filtered.get(0).price<=filtered.get(1).price);
        assertTrue(Catalog.select("不會出現",0,0,false).isEmpty());
        Catalog.Product p=Catalog.byId("demo-2");assertEquals(29,Catalog.recommendations(p,"").size());assertEquals(p.category,Catalog.recommendations(p,"").get(0).category);
        assertEquals(2115,p.price+Catalog.byId("demo-3").price*2);
        assertEquals(430,Catalog.byId("demo-3").pastLow());
        assertEquals(408,Catalog.byId("demo-3").suggestedTarget());
        assertTrue(Catalog.byId("sample-07").suggestedTarget()<Catalog.byId("sample-07").price);
    }
}
