package com.yayalin.savemoneykid;

import androidx.appcompat.app.AppCompatActivity;
import android.content.Context;
import com.google.android.material.button.MaterialButton;
import android.content.res.ColorStateList;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.LayerDrawable;
import android.graphics.drawable.RippleDrawable;
import android.text.Editable;
import android.text.TextWatcher;
import android.text.InputFilter;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.text.Layout;
import android.widget.CheckBox;
import android.widget.ArrayAdapter;
import android.widget.Spinner;
import androidx.activity.OnBackPressedCallback;
import org.json.JSONArray;
import org.json.JSONObject;
import android.app.AlertDialog;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.pm.PackageManager;
import android.os.Build;
import com.google.android.material.shape.ShapeAppearanceModel;
import android.app.DatePickerDialog;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.Window;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.drawable.BitmapDrawable;
import android.widget.HorizontalScrollView;
import android.widget.ImageView;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * 省錢屁孩 Android 版 - 主畫面。
 * 四個分頁：首頁、逛好康、記帳、設定。
 * 無廣告、無付費牆、無追蹤；資料只存在手機本機。
 */
public class MainActivity extends AppCompatActivity {

    // 網站同款配色 savemoneykid.yayalin.com
    static final int BG = 0xFFFFFAF0;      // 米白底
    static final int CARD = 0xFFFFFEF9;    // 卡片白
    static final int INK = 0xFF463A32;     // 深棕主文字
    static final int MUTED = 0xFF75685F;   // 次要文字
    static final int ACCENT = 0xFF8F3E39;  // 品牌紅棕
    static final int YELLOW = 0xFFF5CD52;  // 標記黃
    static final int BORDER = 0xFFDFD2C3;  // 卡片邊框
    static final int GREEN = 0xFF065F46;   // 省到 / 低價綠
    static final int CREAM = 0xFFF4EBDD;   // 淺米區塊

    static final String[] CATS = ExpenseCategories.categories();

    private ExpenseStore store;
    private PriceWatches priceWatches;
    private ReviewFootprints footprints;
    private FeedbackRepository feedback;
    private MemberRepository membership;
    private GoogleAccountPicker googlePicker;
    private Screen memberAuthOwner;
    private MemberRepository.Attempt memberAttempt;
    private android.os.CancellationSignal googleCancellation;
    private static final java.util.concurrent.Executor MEMBER_IO=java.util.concurrent.Executors.newSingleThreadExecutor();
    private static final java.util.concurrent.Executor FEEDBACK_IO=java.util.concurrent.Executors.newSingleThreadExecutor();
    private static final LocalAppLock.Session LOCK_SESSION=new LocalAppLock.Session();
    private static final java.util.concurrent.Executor PIN_IO=java.util.concurrent.Executors.newSingleThreadExecutor();
    private static final int DEVICE_AUTH=1021;
    private LocalAppLock appLock;
    private FrameLayout appHost;
    private LinearLayout appBody;
    private View lockCover,celebration;
    private AlertDialog pinDialog,reviewDialog;
    private androidx.biometric.BiometricPrompt biometricPrompt;
    private Runnable deviceAuthorization;
    private Screen deviceAuthorizationOwner;
    private int authEpoch;
    private boolean pinBusy,activityForeground;
    private Runnable pendingReviewShare;
    private File pendingReviewFile;
    private static final java.util.concurrent.Executor REVIEW_EXPORTS=java.util.concurrent.Executors.newSingleThreadExecutor();
    private FrameLayout content;
    private LinearLayout toolbar;
    private TextView barTitle;
    private TextView cartShortcutLabel;
    private View backShortcut;
    private FrameLayout navWrap;
    private final MaterialButton[] navTabs=new MaterialButton[4];
    private final View[] navMarkers=new View[4];
    private boolean widgetDeferredOnboarding;
    private java.time.LocalDate pendingBirth;
    private Expense editingDraft;
    private static final String[] TAB_NAMES={"首頁","逛好康","記帳","設定"};
    private static final int[] TAB_ICONS={R.drawable.smk_nav_home,R.drawable.smk_nav_bag,R.drawable.smk_nav_book,R.drawable.smk_nav_tools};
    private static final String HOME="home", DEALS="deals", LEDGER="ledger", TOOLS="tools", ADD="add", MONTH="month", SEARCH="search", CART="cart", DETAIL="detail", TOPIC="topic", OFFER="offer", PREF="pref", INTRO="intro", ALERTS="alerts", CONSENT="consent", LEGAL="legal", RECEIPT="receipt", REVIEW="review", SETTING="setting", FAQ="faq", TOUR="tour", FEEDBACK="feedback", LOGIN="login", MEMBER_PROFILE="member_profile", MEMBER_DELETION="member_deletion", AGE="local_age";
    private AppAppearance.Colors palette;
    private final ArrayList<Screen> stack=new ArrayList<>();
    private Screen screen=new Screen(HOME);
    private EditText activeSearch;
    private EditText preferenceBudgetField;
    private ScrollView renderedScroll;
    private SiteEvents siteEvents;
    private android.app.Dialog receiptScanner;
    private Screen receiptPermissionOwner;
    private final LinkedHashMap<String,Integer> cart=new LinkedHashMap<>();
    private final ArrayList<String> recentSearch=new ArrayList<>();
    private static final class Screen {
        String kind, id="", query="", draftAmount, draftNote, draftCategory, draftSubcategory, legal="privacy";
        long draftDate;
        int prefStep, prefTopic=-1, prefSort;
        final java.util.Set<String> prefTags=new java.util.LinkedHashSet<>();
        String prefQuick="";
        int tourIndex;
        String prefGoal="", prefBudget="", quickAmount="", quickSaved;
        int cat, sort, scroll, shown, offerMonth, offerDay, statsOffset, reviewIndex;
        SettingsArea area=SettingsArea.DATA;
        LedgerStats.Period statsPeriod=LedgerStats.Period.MONTH;
        long expenseId;
        boolean lowOnly, focus, receiptBusy, receiptByItems, draftPreciseTime;
        ReceiptQr receipt;
        String receiptMessage;
        FeedbackRepository.State feedbackState;
        MemberRepository.Session memberBinding;
        MemberRepository.Profile memberProfile,profileConflict;
        MemberRepository.Fields memberDraft;
        MemberRepository.Pending deletion;
        boolean memberBusy, memberLoaded, expiryObserved, clearOccupation;
        String memberNotice, memberSubject;
        String reportText="",reportNotice;
        int reportCategory;
        boolean reportBusy,reportLoaded;
        final java.util.Map<String,String> reportReplies=new java.util.HashMap<>();
        Screen(String kind){this.kind=kind;}
    }
    private int currentTab = 0;

    // 記帳表單狀態
    private String selectedCat = null, selectedSubcategory;
    private boolean preciseEntryTime;
    private final Calendar entryDate = Calendar.getInstance(java.util.TimeZone.getTimeZone("Asia/Taipei"));
    private final List<TextView> chipViews = new ArrayList<>();
    private EditText amountInput;
    private EditText noteInput;
    private TextView dateBtn, timeBtn, subcategoryBtn;


    private static final int REQ_PICK_IMAGE = 1001;
    private static final int REQ_EXPORT_THEME = 1002;
    private static final int REQ_IMPORT_THEME = 1003;
    private static final int REQ_WIDGET_PHOTO = 1004;
    private static final int REQ_RECEIPT_PHOTO=1005, RECEIPT_CAMERA_PERMISSION=1006;
    private static final java.util.concurrent.Executor RECEIPT_QUEUE=java.util.concurrent.Executors.newSingleThreadExecutor();
    private static final java.util.concurrent.Executor WIDGET_IMAGE_QUEUE=java.util.concurrent.Executors.newSingleThreadExecutor();

    // 主題檔大小上限（純文字 JSON，正常不到 1 KB）
    static final int MAX_THEME_BYTES = 16 * 1024;

    // 圖片背景的安全上限：檔案最多 24 MB、原圖最長邊 6000px、縮放到最長邊 1080px 存本機。
    static final int MAX_IMAGE_BYTES = 24 * 1024 * 1024;
    static final int MAX_SOURCE_DIM = 6000;
    static final int TARGET_DIM = 1080;

    int dp(float v) {
        return (int) (v * getResources().getDisplayMetrics().density + 0.5f);
    }

    static String money(double v) {
        if (v == Math.floor(v)) return "NT$" + String.format(Locale.US, "%,d", (long) v);
        return "NT$" + String.format(Locale.US, "%,.2f", v);
    }

    @Override protected void onCreate(Bundle state) {
        getDelegate().setLocalNightMode(AppAppearance.mode(this).delegate);
        super.onCreate(state);
        palette=new AppAppearance.Colors(AppAppearance.dark(this));
        appLock=new LocalAppLock(this);
        store = new ExpenseStore(getFilesDir());
        priceWatches=new PriceWatches(this);
        if(!LocalAgeGate.allowsRestricted(this)&&!LocalAgeGate.asked(this))priceWatches.clearVisibleNotices();
        footprints=new ReviewFootprints(this);
        feedback=createFeedbackRepository();
        membership=createMemberRepository();googlePicker=createGooglePicker();
        Context app=getApplicationContext();REVIEW_EXPORTS.execute(()->ReviewExport.cleanup(app));
        Sync.loadCache(this);
        restoreLocal();
        Window w = getWindow();
        w.setStatusBarColor(palette.bg);
        w.setNavigationBarColor(palette.card);
        if(Build.VERSION.SDK_INT>=30){
            android.view.WindowInsetsController bars=w.getDecorView().getWindowInsetsController();
            if(bars!=null){int mask=android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS|android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;bars.setSystemBarsAppearance(palette.dark?0:mask,mask);}
        }else w.getDecorView().setSystemUiVisibility(palette.dark?0:View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR|View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(palette.bg);
        root.setFocusableInTouchMode(true);
        root.addView(buildToolbar());
        content = new FrameLayout(this);
        root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1f));
        root.addView(buildNav());
        // Android 15+ draws under the system bars once this app targets API 36.
        // Keep toolbar, navigation and focused input above bars, cutouts and the keyboard.
        if(Build.VERSION.SDK_INT>=35){
            w.setDecorFitsSystemWindows(false);
            root.setOnApplyWindowInsetsListener((view,insets)->{
                android.graphics.Insets safe=insets.getInsets(android.view.WindowInsets.Type.systemBars()
                    |android.view.WindowInsets.Type.displayCutout()|android.view.WindowInsets.Type.ime());
                view.setPadding(safe.left,safe.top,safe.right,safe.bottom);
                return insets;
            });
        }
        appBody=root;appHost=new FrameLayout(this);appHost.setBackgroundColor(palette.bg);
        appHost.addView(root,new FrameLayout.LayoutParams(-1,-1));setContentView(appHost);
        updateLockDisplay();
        if(Build.VERSION.SDK_INT>=35)root.requestApplyInsets();
        root.requestFocus();
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() {if(appLock!=null&&LOCK_SESSION.locked(appLock.enabled()))finish();else goBack();}
        });
        if (state!=null) restoreUi(state);
        else startAfterLaunch();
    }
    private void startAfterLaunch(){
        if (appPrefs().getInt("legal_version",0)<LEGAL_VERSION) {screen=new Screen(CONSENT); render();}
        else if (CarrierWidget.LEGACY_OPEN.equals(getIntent().getAction())) openCarrier();
        else if (!appPrefs().getBoolean("onboarded",false)&&!LocalAgeGate.asked(this)){screen=new Screen(AGE);render();}
        else if (LedgerReminder.OPEN.equals(getIntent().getAction())&&appPrefs().getBoolean("onboarded",false))showTab(2);
        else if (!appPrefs().getBoolean("onboarded", false)) startGuestGate();
        else if(!appPrefs().getBoolean("tour_done",false)){screen=new Screen(TOUR);render();}
        else showTab(0);
    }
    @Override protected void onStart(){
        super.onStart();
        if(appPrefs().getInt("legal_version",0)>=LEGAL_VERSION){priceWatches.recordOpen();maybeAskForPriceNotifications();if(LedgerReminder.enabled(this))LedgerReminder.update(this,store.all(),false);}
        kickSync();
    }
    @Override protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (CarrierWidget.LEGACY_OPEN.equals(i.getAction())) openCarrier();
        else if(LedgerReminder.OPEN.equals(i.getAction())&&appPrefs().getInt("legal_version",0)>=LEGAL_VERSION&&appPrefs().getBoolean("onboarded",false))showTab(2);
    }
    private void openCarrier(){
        widgetDeferredOnboarding = !appPrefs().getBoolean("onboarded",false);
        showTab(3);openSetting(SettingsArea.CARRIER);
        setIntent(new Intent(this, MainActivity.class));
    }
    private LinearLayout buildToolbar(){
        toolbar=row();
        toolbar.setPadding(dp(9),dp(4),dp(12),dp(4));
        toolbar.setMinimumHeight(dp(56));
        toolbar.setBackgroundColor(palette.bg);
        ImageView back=icon(R.drawable.smk_back,palette.ink);
        back.setPadding(dp(9),dp(9),dp(9),dp(9));
        back.setContentDescription("返回");
        back.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);
        back.setBackground(ripple(palette.bg,0,24));
        back.setOnClickListener(v->goBack());
        toolbar.addView(back,new LinearLayout.LayoutParams(dp(44),dp(48)));
        backShortcut=back;
        barTitle=label("",19,palette.ink,Typeface.BOLD);
        barTitle.setMaxLines(1);
        barTitle.setEllipsize(android.text.TextUtils.TruncateAt.END);
        barTitle.setPadding(dp(6),0,dp(4),0);
        weight(toolbar,barTitle);
        toolbar.addView(shortcut(R.drawable.smk_search,"搜尋商品",false,()->openSearch()));
        toolbar.addView(shortcut(R.drawable.smk_cart,"購物車",true,()->{if(!CART.equals(screen.kind)) open(new Screen(CART));}));
        return toolbar;
    }
    private View shortcut(int res,String description,boolean badge,Runnable run){
        LinearLayout b=row();
        b.setGravity(Gravity.CENTER);
        b.setMinimumWidth(dp(48)); b.setMinimumHeight(dp(48));
        b.setPadding(dp(9),0,dp(9),0);
        b.setBackground(ripple(palette.card,palette.border,28));
        b.setContentDescription(description);
        b.setOnClickListener(v->run.run());
        ImageView i=icon(res,palette.ink);
        b.addView(i,new LinearLayout.LayoutParams(dp(23),dp(23)));
        if(badge){cartShortcutLabel=label("",12,palette.accent,Typeface.BOLD);b.addView(cartShortcutLabel);}
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-2,-2);lp.leftMargin=dp(5);b.setLayoutParams(lp);
        return b;
    }
    private View buildNav(){
        navWrap=new FrameLayout(this);
        LinearLayout bar=vertical();bar.setBackgroundColor(palette.card);
        final int coral=palette.dark?palette.accent:0xFFB34F45;
        View rule=new View(this);rule.setBackgroundColor(palette.border);bar.addView(rule,new LinearLayout.LayoutParams(-1,dp(1)));
        LinearLayout tabs=row();tabs.setGravity(Gravity.TOP);tabs.setBaselineAligned(false);tabs.setPadding(dp(9),0,dp(9),dp(3));
        int[][] states={new int[]{android.R.attr.state_checked},new int[]{}};
        ColorStateList ink=new ColorStateList(states,new int[]{palette.accent,palette.muted});
        for(int i=0;i<TAB_NAMES.length;i++){
            final int tab=i;
            FrameLayout cell=new FrameLayout(this);
            MaterialButton item=new MaterialButton(this);
            item.setInsetTop(0);item.setInsetBottom(0);item.setElevation(0);item.setStateListAnimator(null);
            item.setMinWidth(0);item.setMinimumWidth(0);item.setMinimumHeight(dp(60));
            item.setPadding(dp(3),dp(10),dp(3),dp(4));item.setLetterSpacing(0);item.setAllCaps(false);
            item.setGravity(Gravity.CENTER);item.setTextSize(11);item.setMaxLines(1);
            item.setIconResource(TAB_ICONS[i]);item.setIconSize(dp(23));item.setIconPadding(dp(4));item.setIconGravity(MaterialButton.ICON_GRAVITY_TEXT_TOP);
            item.setText(TAB_NAMES[i]);item.setTextColor(ink);item.setIconTint(ink);
            item.setShapeAppearanceModel(ShapeAppearanceModel.builder().setAllCornerSizes(dp(9)).build());
            item.setStrokeWidth(0);item.setBackgroundTintList(ColorStateList.valueOf(0x00000000));item.setRippleColor(ColorStateList.valueOf(0x18B34F45));
            item.setCheckable(true);item.setToggleCheckedStateOnClick(false);
            item.setOnClickListener(v->showTab(tab));
            item.setAccessibilityDelegate(new View.AccessibilityDelegate(){@Override public void onInitializeAccessibilityNodeInfo(View v,android.view.accessibility.AccessibilityNodeInfo info){
                super.onInitializeAccessibilityNodeInfo(v,info);info.setSelected(tab==currentTab);
            }});
            cell.addView(item,new FrameLayout.LayoutParams(-1,-2));navTabs[i]=item;
            View marker=new View(this);marker.setBackground(shape(coral,0,2));marker.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
            FrameLayout.LayoutParams mlp=new FrameLayout.LayoutParams(dp(24),dp(2),Gravity.TOP|Gravity.CENTER_HORIZONTAL);mlp.topMargin=dp(4);
            cell.addView(marker,mlp);navMarkers[i]=marker;weight(tabs,cell);
        }
        bar.addView(tabs,new LinearLayout.LayoutParams(-1,-2));navWrap.addView(bar,new FrameLayout.LayoutParams(-1,-2));return navWrap;
    }
    void showTab(int i) {
        if(i<0||i>3) return;
        hideKeyboard(); stack.clear(); currentTab=i;
        if(widgetDeferredOnboarding&&i!=3&&!appPrefs().getBoolean("onboarded",false)){
            widgetDeferredOnboarding=false;screen=new Screen(!LocalAgeGate.asked(this)?AGE:(memberConfigured()||reviewConfigured())?LOGIN:INTRO);
        } else screen=new Screen(new String[]{HOME,DEALS,LEDGER,TOOLS}[i]);
        render();
    }
    private void open(Screen next){
        if(renderedScroll!=null) screen.scroll=renderedScroll.getScrollY();
        saveForm(screen);
        if(preferenceBudgetField!=null)screen.prefBudget=preferenceBudgetField.getText().toString();
        hideKeyboard(); stack.add(screen); screen=next;render();
    }
    private void goBack(){
        if(AGE.equals(screen.kind)&&stack.isEmpty()){finish();return;}
        if(LOGIN.equals(screen.kind)){beginGuestPreferences();return;}
        if(TOUR.equals(screen.kind)){if(screen.tourIndex>0){screen.tourIndex--;renderHere();}else finishTour();return;}
        if(questionScreen()&&screen.prefStep>0){moveQuestion(screen.prefStep-1);return;}
        if(!stack.isEmpty()){
            hideKeyboard();screen=stack.remove(stack.size()-1);render();
        }else if(INTRO.equals(screen.kind)||CONSENT.equals(screen.kind)){finish();}
        else if(currentTab!=0)showTab(0);else finish();
    }
    private void hideKeyboard(){
        View v=getCurrentFocus();if(v!=null){((InputMethodManager)getSystemService(INPUT_METHOD_SERVICE)).hideSoftInputFromWindow(v.getWindowToken(),0); v.clearFocus();}
    }
    private void selectTabIndicator(){
        for(int i=0;i<navTabs.length;i++){
            MaterialButton item=navTabs[i];boolean active=i==currentTab;
            item.setChecked(active);item.setSelected(active);navMarkers[i].setVisibility(active?View.VISIBLE:View.INVISIBLE);
            item.setTypeface(Typeface.create(active?"sans-serif":"sans-serif-medium",active?Typeface.BOLD:Typeface.NORMAL));
        }
    }
    private void refreshCartBadge(){
        int count=0;for(Map.Entry<String,Integer> q:cart.entrySet())if(visibleProduct(q.getKey())!=null)count+=q.getValue();
        cartShortcutLabel.setText(count>0?" "+count:"");
        ((View)cartShortcutLabel.getParent()).setContentDescription(count>0?"購物車，"+count+" 件":"購物車");
    }
    private void render(){
        if(memberAuthOwner!=null&&memberAuthOwner!=screen)cancelGoogleAttempt();
        content.removeAllViews();renderedScroll=null;activeSearch=null;preferenceBudgetField=null;
        boolean intro=INTRO.equals(screen.kind);
        backShortcut.setVisibility(stack.isEmpty()&&!(questionScreen()&&screen.prefStep>0)?View.GONE:View.VISIBLE);
        toolbar.setVisibility(AGE.equals(screen.kind)?View.GONE:View.VISIBLE);
        navWrap.setVisibility(AGE.equals(screen.kind)||questionScreen()||SEARCH.equals(screen.kind)||REVIEW.equals(screen.kind)?View.GONE:View.VISIBLE);
        selectTabIndicator();refreshCartBadge();
        View panel;
        switch(screen.kind){
            case DEALS: barTitle.setText("逛好康");panel=buildDeals();break;
            case LEDGER: barTitle.setText("記帳");panel=buildLedger();break;
            case ADD: barTitle.setText(screen.expenseId>0?"編輯支出":"記一筆");panel=buildAdd();break;
            case REVIEW: barTitle.setText(ReviewStory.name(screen.statsPeriod));panel=buildReview();break;
            case MONTH: barTitle.setText("記帳統計");panel=buildOverview();break;
            case RECEIPT: barTitle.setText("掃描紙本發票");panel=buildReceipt();break;
            case TOOLS: barTitle.setText("設定");panel=buildSettingsHome();break;
            case SETTING: barTitle.setText(screen.area.label);panel=buildSetting();break;
            case FAQ: barTitle.setText("常見問題");panel=buildFaq();break;
            case FEEDBACK: barTitle.setText("問題回報");panel=buildFeedback();break;
            case LOGIN: barTitle.setText("省錢屁孩");panel=buildLogin();break;
            case MEMBER_PROFILE: barTitle.setText("基本資料");panel=buildMemberProfile();break;
            case MEMBER_DELETION: barTitle.setText("刪除帳號");panel=buildMemberDeletion();break;
            case AGE: panel=buildLocalAge();break;
            case CONSENT: barTitle.setText("開始之前");panel=buildConsent();break;
            case LEGAL: barTitle.setText("terms".equals(screen.legal)?"服務條款":"隱私權政策");panel=buildLegal();break;
            case ALERTS: barTitle.setText("到價提醒");panel=buildAlerts();break;
            case SEARCH: barTitle.setText("搜尋商品");panel=buildSearch();break;
            case CART: barTitle.setText("購物車");panel=buildCart();break;
            case DETAIL: barTitle.setText("商品詳情");panel=buildDetail();break;
            case TOPIC: barTitle.setText(Catalog.TOPICS[screen.cat]);panel=screen.cat==Catalog.CALENDAR_TOPIC?buildOfferCalendar():buildTopic();break;
            case OFFER: barTitle.setText("優惠詳情");panel=buildOfferDetail();break;
            case TOUR:barTitle.setText("新手導覽");panel=buildTour();break;
            case INTRO: case PREF: barTitle.setText(intro?"省錢屁孩":"首頁偏好");panel=buildPreference(intro);break;
            default: barTitle.setText("首頁");panel=buildHome();break;
        }
        content.addView(panel,new FrameLayout.LayoutParams(-1,-1));
        if(panel instanceof ScrollView) renderedScroll=(ScrollView)panel;
        if(ADD.equals(screen.kind)) restoreForm(screen);
        if(renderedScroll!=null && screen.scroll>0){ScrollView restore=renderedScroll; int y=screen.scroll;restore.post(()->restore.scrollTo(0,y));}
    }

    // ---------- 共用小元件 ----------

    private GradientDrawable cardBg() {
        GradientDrawable g = new GradientDrawable();
        g.setColor(palette.card);
        g.setCornerRadius(dp(16));
        g.setStroke(dp(1), palette.border);
        return g;
    }

    private TextView label(String s, float sp, int color, int style) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(sp);
        t.setTextColor(color);
        t.setTypeface(null, style);
        return t;
    }

    private void addWithMargin(LinearLayout parent, View v, int top, int bottom) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.topMargin = dp(top);
        lp.bottomMargin = dp(bottom);
        parent.addView(v, lp);
    }

    private LinearLayout card(int paddingDp) {
        LinearLayout c = new LinearLayout(this);
        c.setOrientation(LinearLayout.VERTICAL);
        c.setBackground(cardBg());
        int p = dp(paddingDp);
        c.setPadding(p, p, p, p);
        return c;
    }

    // ---------- 記帳 ----------

    private View buildAdd() {
        if(screen.expenseId>0){
            editingDraft=null;
            for(Expense e:store.all())if(e.id==screen.expenseId){editingDraft=e;break;}
        }
        selectedCat=editingDraft==null?null:editingDraft.cat;
        selectedSubcategory=editingDraft==null?null:editingDraft.subcategory;
        preciseEntryTime=screen.expenseId==0;
        entryDate.setTimeInMillis(System.currentTimeMillis());
        entryDate.set(Calendar.SECOND,0);entryDate.set(Calendar.MILLISECOND,0);
        if(editingDraft!=null&&screen.expenseId>0){
            if(editingDraft.spentAt>0){preciseEntryTime=true;entryDate.setTimeInMillis(editingDraft.spentAt);}
            else try{
                java.time.LocalDate day=java.time.LocalDate.parse(editingDraft.date);
                entryDate.set(day.getYear(),day.getMonthValue()-1,day.getDayOfMonth());
            }catch(java.time.DateTimeException ignored){}
        }
        chipViews.clear();

        ScrollView sv = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        int p = dp(20);
        col.setPadding(p,dp(12),p,dp(24));
        sv.addView(col);

        addWithMargin(col,label("手動記帳 · 資料只存在這支手機",13,palette.muted,Typeface.NORMAL),0,12);

        LinearLayout form = card(16);

        LinearLayout amountHead=row();weight(amountHead,label("金額",12,palette.muted,Typeface.BOLD));
        if(editingDraft==null)amountHead.addView(new PiggyScene(this,PiggyScene.Pose.PERCH,true),new LinearLayout.LayoutParams(dp(62),dp(47)));
        form.addView(amountHead);
        LinearLayout amountRow = new LinearLayout(this);
        amountRow.setOrientation(LinearLayout.HORIZONTAL);
        amountRow.setGravity(Gravity.CENTER_VERTICAL);
        TextView cur = label("NT$ ", 22, palette.muted, Typeface.BOLD);
        amountRow.addView(cur);
        amountInput = new EditText(this);
        amountInput.setInputType(InputType.TYPE_CLASS_NUMBER);
        amountInput.setFilters(new InputFilter[]{new InputFilter.LengthFilter(9)});
        if(editingDraft!=null) amountInput.setText(editingDraft.amount==(long)editingDraft.amount?Long.toString((long)editingDraft.amount):Double.toString(editingDraft.amount));
        amountInput.setTextSize(26);
        amountInput.setTextColor(palette.ink);
        amountInput.setTypeface(null, Typeface.BOLD);
        amountInput.setHint("0");
        amountInput.setContentDescription("支出金額，台幣");
        amountInput.setBackground(null);
        amountRow.addView(amountInput, new LinearLayout.LayoutParams(0, -2, 1f));
        addWithMargin(form, amountRow, 2, 10);

        form.addView(label("分類", 12, palette.muted, Typeface.BOLD));
        LinearLayout chipsWrap = new LinearLayout(this);
        chipsWrap.setOrientation(LinearLayout.VERTICAL);
        List<String> options=new ArrayList<>(java.util.Arrays.asList(orderedExpenseCategories()));
        if(selectedCat!=null&&!options.contains(selectedCat))options.add(0,selectedCat);
        for (int r = 0; r*4 < options.size(); r++) {
            LinearLayout rowC = new LinearLayout(this);
            rowC.setOrientation(LinearLayout.HORIZONTAL);
            for (int i = 0; i < 4; i++) {
                if(r*4+i>=options.size()){rowC.addView(new View(this),new LinearLayout.LayoutParams(0,1,1f));continue;}
                final String cat = options.get(r * 4 + i);
                TextView chip = new TextView(this);
                chip.setText(cat);
                chip.setTextSize(13);
                chip.setGravity(Gravity.CENTER);
                chip.setPadding(0, dp(5), 0, dp(5));
                chip.setMinHeight(dp(44));
                styleChip(chip, cat.equals(selectedCat));
                chip.setTag(cat);
                chip.setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        if(!cat.equals(selectedCat))selectedSubcategory=null;
                        selectedCat = cat;
                        updateSubcategory();
                        for (TextView cv : chipViews) styleChip(cv, cat.equals(cv.getTag()));
                    }
                });
                chipViews.add(chip);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, -2, 1f);
                lp.setMargins(dp(3), dp(3), dp(3), dp(3));
                rowC.addView(chip, lp);
            }
            chipsWrap.addView(rowC);
        }
        addWithMargin(form, chipsWrap, 4, 10);

        subcategoryBtn=action("細分類（選填）",palette.card,()->{
            String[] details=ExpenseCategories.details(selectedCat);
            String[] labels=new String[details.length+1];labels[0]="不分細";System.arraycopy(details,0,labels,1,details.length);
            int checked=selectedSubcategory==null?0:java.util.Arrays.asList(labels).indexOf(selectedSubcategory);
            new AlertDialog.Builder(this).setTitle("細分類").setSingleChoiceItems(labels,checked,(dialog,index)->{
                selectedSubcategory=index==0?null:labels[index];updateSubcategory();dialog.dismiss();
            }).setNegativeButton("取消",null).show();
        });
        addWithMargin(form,subcategoryBtn,0,9);updateSubcategory();
        form.addView(label("時間",12,palette.muted,Typeface.BOLD));
        LinearLayout when=row();
        dateBtn=action("",palette.card,()->{
            DatePickerDialog dialog=new DatePickerDialog(this,(view,y,m,d)->{entryDate.set(y,m,d);updateDateBtn();},
                entryDate.get(Calendar.YEAR),entryDate.get(Calendar.MONTH),entryDate.get(Calendar.DAY_OF_MONTH));
            java.time.LocalDate today=java.time.LocalDate.now(SiteEvents.TAIPEI);
            Calendar pickerLimit=Calendar.getInstance();
            pickerLimit.set(today.getYear(),today.getMonthValue()-1,today.getDayOfMonth(),23,59,59);
            dialog.getDatePicker().setMaxDate(pickerLimit.getTimeInMillis());dialog.show();
        });
        timeBtn=action("",palette.card,()->new android.app.TimePickerDialog(this,(view,h,m)->{
            entryDate.set(Calendar.HOUR_OF_DAY,h);entryDate.set(Calendar.MINUTE,m);
            entryDate.set(Calendar.SECOND,0);entryDate.set(Calendar.MILLISECOND,0);preciseEntryTime=true;updateDateBtn();
        },entryDate.get(Calendar.HOUR_OF_DAY),entryDate.get(Calendar.MINUTE),true).show());
        weight(when,dateBtn);hspace(when,8);weight(when,timeBtn);
        addWithMargin(form,when,3,9);updateDateBtn();

        form.addView(label("備註（可留白）", 12, palette.muted, Typeface.BOLD));
        noteInput = new EditText(this);
        noteInput.setTextSize(15);
        noteInput.setTextColor(palette.ink);
        noteInput.setHint("例如：午餐、手搖飲");
        noteInput.setContentDescription("支出備註，可留白");
        noteInput.setSingleLine(true);
        noteInput.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        noteInput.setFilters(new InputFilter[]{new InputFilter.LengthFilter(200)});
        if(editingDraft!=null&&screen.expenseId>0) noteInput.setText(editingDraft.note);
        noteInput.setBackground(null);
        addWithMargin(form, noteInput, 0, 12);

        TextView save = new TextView(this);
        save.setText(screen.expenseId>0?"儲存修改":"儲存這一筆");
        save.setTextSize(16);
        save.setTextColor(palette.textOn(palette.accent));
        save.setTypeface(null, Typeface.BOLD);
        save.setGravity(Gravity.CENTER);
        GradientDrawable sb = new GradientDrawable();
        sb.setColor(palette.accent);
        sb.setCornerRadius(dp(12));
        save.setBackground(sb);
        save.setPadding(0, dp(14), 0, dp(14));
        save.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                saveExpense();
            }
        });
        form.addView(save);
        addWithMargin(col, form, 0, 16);

        return sv;
    }

    private void styleChip(TextView chip, boolean selected) {
        GradientDrawable g = new GradientDrawable();
        g.setCornerRadius(dp(10));
        if (selected) {
            g.setColor(palette.yellow);
            g.setStroke(dp(1), palette.ink);
            chip.setTypeface(null, Typeface.BOLD);
        } else {
            g.setColor(palette.cream);
            g.setStroke(dp(1), palette.border);
            chip.setTypeface(null, Typeface.NORMAL);
        }
        chip.setTextColor(selected?palette.textOn(palette.yellow):palette.ink);
        chip.setSelected(selected);
        chip.setBackground(g);
    }

    private void updateSubcategory(){
        subcategoryBtn.setVisibility(ExpenseCategories.details(selectedCat).length==0?View.GONE:View.VISIBLE);
        subcategoryBtn.setText(selectedSubcategory==null?"細分類（選填）":"細分類："+selectedSubcategory);
    }
    private static String taipeiDate(long ms,String pattern){
        SimpleDateFormat format=new SimpleDateFormat(pattern,Locale.TAIWAN);
        format.setTimeZone(java.util.TimeZone.getTimeZone("Asia/Taipei"));
        return format.format(new java.util.Date(ms));
    }
    private void updateDateBtn(){
        long ms=entryDate.getTimeInMillis();
        dateBtn.setText(taipeiDate(ms,"yyyy/MM/dd"));
        timeBtn.setText(preciseEntryTime?taipeiDate(ms,"HH:mm"):"加上時間");
        dateBtn.setContentDescription("支出日期 "+dateBtn.getText());
        timeBtn.setContentDescription("支出時間 "+timeBtn.getText());
    }

    private void saveExpense() {
        if(screen.expenseId>0&&editingDraft==null){toast("找不到要修改的支出");return;}
        String raw = amountInput.getText().toString().trim();
        double amount;
        try {
            amount = Double.parseDouble(raw);
        } catch (Exception e) {
            Toast.makeText(this, "請輸入金額", Toast.LENGTH_SHORT).show();
            return;
        }
        if (!Double.isFinite(amount) || amount <= 0 || amount > 999999999 || (!raw.matches("[0-9]{1,9}") && (screen.expenseId==0 || editingDraft==null || amount!=editingDraft.amount))) {
            Toast.makeText(this, "請輸入 1 到 999,999,999 元的整數", Toast.LENGTH_SHORT).show();
            return;
        }
        if (selectedCat == null) {
            Toast.makeText(this, "請選一個分類", Toast.LENGTH_SHORT).show();
            return;
        }
        long now=System.currentTimeMillis(),when=entryDate.getTimeInMillis();
        String date=taipeiDate(when,"yyyy-MM-dd");
        if(date.compareTo(taipeiDate(now,"yyyy-MM-dd"))>0||preciseEntryTime&&when>now){toast("支出時間不能晚於現在");return;}
        String note=noteInput.getText().toString().trim();
        if(note.codePointCount(0,note.length())>120 && (editingDraft==null||!note.equals(editingDraft.note))){noteInput.setError("備註最多 120 字");return;}
        Expense e=new Expense(now,date,amount,selectedCat,note,now);
        e.subcategory=selectedSubcategory;e.spentAt=preciseEntryTime?when:0;
        if(screen.expenseId>0&&editingDraft!=null){e.id=editingDraft.id;e.createdAt=editingDraft.createdAt;e.localReceiptId=editingDraft.localReceiptId;}
        if(!store.put(e)){toast("這筆記帳沒有存成功，請再試一次");return;}
        toast(screen.expenseId>0?"已儲存修改":"已記下來了");
        boolean changed=screen.expenseId>0;editingDraft=null;
        goBack();celebrateLedger(changed);
    }

    private View entryRow(final Expense e, boolean deletable) {
        LinearLayout rowC = card(12);
        LinearLayout inner = new LinearLayout(this);
        inner.setOrientation(LinearLayout.HORIZONTAL);
        inner.setGravity(Gravity.CENTER_VERTICAL);

        TextView emoji = label(e.cat.length()>1?e.cat.substring(0,1):e.cat, 17, palette.ink, Typeface.BOLD);
        emoji.setGravity(Gravity.CENTER);
        GradientDrawable eb = new GradientDrawable();
        eb.setColor(palette.cream);
        eb.setCornerRadius(dp(10));
        emoji.setBackground(eb);
        LinearLayout.LayoutParams elp = new LinearLayout.LayoutParams(dp(42), dp(42));
        elp.rightMargin = dp(10);
        inner.addView(emoji, elp);

        LinearLayout mid = new LinearLayout(this);
        mid.setOrientation(LinearLayout.VERTICAL);
        String title = e.cat + (e.subcategory==null?"":" · "+e.subcategory) + (e.note.isEmpty() ? "" : " · " + e.note);
        mid.addView(label(title, 14, palette.ink, Typeface.BOLD));
        mid.addView(label(e.date+(e.spentAt>0?" · "+taipeiDate(e.spentAt,"HH:mm"):""),11,palette.muted,Typeface.NORMAL));
        inner.addView(mid, new LinearLayout.LayoutParams(0, -2, 1f));

        inner.addView(label(money(e.amount), 15, palette.accent, Typeface.BOLD));
        rowC.addView(inner);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.bottomMargin = dp(8);
        rowC.setLayoutParams(lp);

        if(deletable) {
            rowC.setOnClickListener(v->expenseActions(e));
            rowC.setOnLongClickListener(v->{expenseActions(e);return true;});
        }
        return rowC;
    }

    // ---------- 月總覽 ----------

    private View buildOverview() {
        ScrollView sv = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        int p = dp(20);
        col.setPadding(p, dp(16), p, dp(24));
        sv.addView(col);



        LinearLayout periods=row();
        LedgerStats.Period[] ordered=LedgerStats.Period.values(); String[] names={"週","月","年"};
        for(int i=0;i<ordered.length;i++){
            LedgerStats.Period period=ordered[i];TextView choice=action(names[i],screen.statsPeriod==period?palette.yellow:palette.card,()->{
                screen.statsPeriod=period;screen.statsOffset=0;renderHere();
            }); choice.setSelected(screen.statsPeriod==period);
            weight(periods,choice);if(i+1<ordered.length)hspace(periods,8);
        }
        addWithMargin(col,periods,0,10);
        LedgerStats stats=new LedgerStats(screen.statsPeriod,screen.statsOffset,java.time.LocalDate.now(SiteEvents.TAIPEI),store.all());
        String unit=names[screen.statsPeriod.ordinal()];
        LinearLayout nav=row(); nav.setGravity(Gravity.CENTER_VERTICAL);
        TextView prev=action("‹",palette.card,()->{screen.statsOffset--;renderHere();});prev.setContentDescription("上一"+unit);
        TextView next=action("›",palette.card,()->{screen.statsOffset++;renderHere();});next.setContentDescription("下一"+unit);next.setEnabled(screen.statsOffset<0);
        nav.addView(prev,new LinearLayout.LayoutParams(dp(48),dp(44)));
        TextView interval=heading(stats.label(),17);interval.setGravity(Gravity.CENTER);weight(nav,interval);
        nav.addView(next,new LinearLayout.LayoutParams(dp(48),dp(44)));
        addWithMargin(col,nav,0,12);
        List<Expense> items=stats.rows;double total=stats.total;
        LinearLayout totalCard=card(16);totalCard.addView(caption("這段期間的總支出"));
        addWithMargin(totalCard,label(money(total),32,palette.accent,Typeface.BOLD),2,8);
        if(!items.isEmpty()){
            totalCard.addView(heading(screen.statsPeriod==LedgerStats.Period.YEAR?"每月支出":"每日支出",15));
            LedgerBars bars=new LedgerBars(stats);
            LinearLayout.LayoutParams chartBox=new LinearLayout.LayoutParams(-1,dp(138));
            chartBox.topMargin=dp(6);chartBox.bottomMargin=dp(9);totalCard.addView(bars,chartBox);
            totalCard.addView(caption("共 "+items.size()+" 筆 · 平均每筆 "+money(total/items.size())));
        }
        addWithMargin(col,totalCard,0,12);
        addWithMargin(col,action(ReviewStory.name(screen.statsPeriod),palette.yellow,()->openReview(screen.statsPeriod,screen.statsOffset)),0,12);

        // 分類佔比
        LinearLayout catCard = card(16);
        catCard.addView(label("分類佔比", 14, palette.ink, Typeface.BOLD));
        Map<String, Double> byCat = new LinkedHashMap<>();
        for (String c : CATS) byCat.put(c, 0.0);
        for (Expense e : items) {
            Double v = byCat.get(e.cat);
            byCat.put(e.cat, (v == null ? 0 : v) + e.amount);
        }
        double max = 0;
        for (double v : byCat.values()) max = Math.max(max, v);
        if (max <= 0) {
            addWithMargin(catCard, label("這段期間還沒有紀錄。", 13, palette.muted, Typeface.NORMAL), 8, 0);
        } else {
            for (Map.Entry<String, Double> en : byCat.entrySet()) {
                double v = en.getValue();
                if (v <= 0) continue;
                LinearLayout crow = new LinearLayout(this);
                crow.setOrientation(LinearLayout.VERTICAL);
                LinearLayout top = new LinearLayout(this);
                top.setOrientation(LinearLayout.HORIZONTAL);
                top.addView(label(en.getKey(), 13, palette.ink, Typeface.NORMAL),
                        new LinearLayout.LayoutParams(0, -2, 1f));
                top.addView(label(money(v) + " · " + Math.round(100*v/total) + "%", 13, palette.ink, Typeface.BOLD));
                crow.addView(top);
                LinearLayout track = new LinearLayout(this);
                track.setOrientation(LinearLayout.HORIZONTAL);
                track.setWeightSum((float) total);
                View bar = new View(this);
                GradientDrawable barBg = new GradientDrawable();
                barBg.setColor(en.getKey().equals(topCat(byCat)) ? palette.yellow : palette.accent);
                barBg.setCornerRadius(dp(4));
                bar.setBackground(barBg);
                track.addView(bar, new LinearLayout.LayoutParams(0, dp(8), (float) v));
                View spacer = new View(this);
                track.addView(spacer, new LinearLayout.LayoutParams(0, dp(8), (float) (total - v)));
                GradientDrawable trackBg = new GradientDrawable();
                trackBg.setColor(palette.cream);
                trackBg.setCornerRadius(dp(4));
                track.setBackground(trackBg);
                addWithMargin(crow, track, 4, 0);
                addWithMargin(catCard, crow, 10, 0);
            }
        }
        addWithMargin(col, catCard, 0, 12);

        // 每日明細
        addWithMargin(col, label("每日明細", 14, palette.ink, Typeface.BOLD), 4, 8);
        if (items.isEmpty()) {
            addWithMargin(col, label("到「記帳」分頁新增一筆支出。", 13, palette.muted, Typeface.NORMAL), 0, 0);
        }
        Map<String, List<Expense>> byDay = new LinkedHashMap<>();
        for (Expense e : items) {
            List<Expense> day = byDay.get(e.date);
            if (day == null) {
                day = new ArrayList<>();
                byDay.put(e.date, day);
            }
            day.add(e);
        }
        for (Map.Entry<String, List<Expense>> en : byDay.entrySet()) {
            double dayTotal = ExpenseStore.total(en.getValue());
            addWithMargin(col, label(en.getKey() + " · " + money(dayTotal), 12, palette.muted, Typeface.BOLD), 8, 4);
            for (Expense e : en.getValue()) {
                col.addView(entryRow(e, true));
            }
        }
        return sv;
    }

    private final class LedgerBars extends View {
        private final LedgerStats stats;private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        LedgerBars(LedgerStats stats){
            super(MainActivity.this);this.stats=stats;setLayoutParams(new LinearLayout.LayoutParams(-1,dp(138)));
            StringBuilder spoken=new StringBuilder("支出長條圖，");
            for(int i=0;i<stats.bars.length;i++)if(stats.bars[i]>0){
                java.time.LocalDate date=stats.period==LedgerStats.Period.YEAR?stats.start.plusMonths(i):stats.start.plusDays(i);
                spoken.append(date.getMonthValue()).append(" 月");
                if(stats.period!=LedgerStats.Period.YEAR)spoken.append(date.getDayOfMonth()).append(" 日");
                spoken.append(money(stats.bars[i])).append("；");
            }
            setContentDescription(spoken.toString());setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);
        }
        @Override protected void onDraw(Canvas canvas){
            super.onDraw(canvas);double max=1;for(double amount:stats.bars)max=Math.max(max,amount);
            float bottom=getHeight()-dp(21),top=dp(5),step=(float)getWidth()/stats.bars.length;
            paint.setColor(palette.border);paint.setStrokeWidth(dp(1));canvas.drawLine(0,bottom,getWidth(),bottom,paint);
            int stride=stats.bars.length>12?7:1;
            for(int i=0;i<stats.bars.length;i++){
                float center=(i+.5f)*step;
                if(stats.bars[i]>0){paint.setColor(palette.accent);float height=(float)((bottom-top)*stats.bars[i]/max);
                    canvas.drawRoundRect(center-step*.29f,bottom-height,center+step*.29f,bottom,dp(3),dp(3),paint);}
                if(i%stride==0){paint.setColor(palette.muted);paint.setTextAlign(Paint.Align.CENTER);paint.setTextSize(dp(10));
                    int tick=stats.period==LedgerStats.Period.WEEK?stats.start.plusDays(i).getDayOfMonth():i+1;
                    canvas.drawText(String.valueOf(tick),center,getHeight()-dp(5),paint);}
            }
        }
    }

    // ---------- 隱私權政策與服務條款 ----------

    private View buildConsent(){
        ScrollView s=page();LinearLayout p=column(s);
        addWithMargin(p,heading("開始之前",26),0,6);
        addWithMargin(p,caption("記帳、發票、照片和載具存在這支手機。不登入也能使用。若你選擇登入、儲存會員資料或送出回報，App 才會傳送該功能所需資料。"),0,12);
        addWithMargin(p,banner("以下為測試版文件，正式發布前會確認。"),0,12);
        addWithMargin(p,legalEntry("隱私權政策","資料怎麼存、會不會上傳",R.drawable.smk_guide,"privacy"),0,8);
        addWithMargin(p,legalEntry("服務條款","服務範圍與分潤連結",R.drawable.smk_book,"terms"),0,16);
        addWithMargin(p,action("我已了解",palette.yellow,this::acceptLegal),0,8);
        addWithMargin(p,caption("按了才會進入 App，只問這一次。之後可隨時在「設定」重新查看。"),0,4);
        return s;
    }
    private View legalEntry(String title,String subtitle,int res,String doc){
        LinearLayout h=hard(palette.card,14);LinearLayout r=row();
        ImageView i=icon(res,palette.ink);i.setBackground(shape(palette.cream,0,12));i.setPadding(dp(8),dp(8),dp(8),dp(8));r.addView(i,new LinearLayout.LayoutParams(dp(40),dp(40)));hspace(r,11);
        LinearLayout t=vertical();t.addView(heading(title,17));t.addView(caption(subtitle));weight(r,t);
        r.addView(icon(R.drawable.smk_arrow,palette.muted),new LinearLayout.LayoutParams(dp(22),dp(22)));h.addView(r);
        h.setContentDescription(title);h.setOnClickListener(v->{Screen next=new Screen(LEGAL);next.legal=doc;open(next);});
        return h;
    }
    private void acceptLegal(){
        appPrefs().edit().putInt("legal_version",LEGAL_VERSION).apply();
        priceWatches.recordOpen();
        kickSync();
        startAfterLaunch();
    }
    private View buildLocalAge(){
        ScrollView scroll=page();LinearLayout body=column(scroll);
        addWithMargin(body,heading("先確認一下年齡",26),8,8);
        addWithMargin(body,caption("生日只用來判斷這支手機是否顯示限齡商品，不會儲存生日或上傳。略過也能正常記帳和逛一般好康。"),0,14);
        addWithMargin(body,action(pendingBirth==null?"選擇出生日期":pendingBirth.toString(),palette.card,()->{
            java.time.LocalDate today=LocalAgeGate.today(), initial=pendingBirth==null?today:pendingBirth;
            DatePickerDialog d=new DatePickerDialog(this,(v,y,m,a)->{pendingBirth=java.time.LocalDate.of(y,m+1,a);renderHere();},initial.getYear(),initial.getMonthValue()-1,initial.getDayOfMonth());
            d.getDatePicker().setMaxDate(today.atTime(12,0).atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli());
            d.getDatePicker().setMinDate(today.minusYears(120).atTime(12,0).atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli());d.show();
        }),0,9);
        TextView save=action("確認",palette.yellow,()->applyLocalAge(pendingBirth));save.setEnabled(pendingBirth!=null);save.setAlpha(pendingBirth==null?.46f:1f);addWithMargin(body,save,0,8);
        addWithMargin(body,action("先略過（隱藏限齡商品）",palette.card,()->applyLocalAge(null)),0,6);
        if(!stack.isEmpty())addWithMargin(body,action("取消",palette.card,()->{pendingBirth=null;goBack();}),0,8);
        return scroll;
    }
    private void applyLocalAge(java.time.LocalDate birth){
        LocalAgeGate.save(this,birth);pendingBirth=null;
        if(!LocalAgeGate.allowsRestricted(this))priceWatches.clearVisibleNotices();
        if(!stack.isEmpty())goBack();else startAfterLaunch();
    }
    private List<Catalog.Product> visibleProducts(){return visibleProductRows(Catalog.ALL);}
    private List<Catalog.Product> visibleProductRows(List<Catalog.Product> rows){
        if(LocalAgeGate.allowsRestricted(this))return rows;
        List<Catalog.Product> visible=new ArrayList<>();for(Catalog.Product p:rows)if(!p.restricted)visible.add(p);return visible;
    }
    private Catalog.Product visibleProduct(String id){
        Catalog.Product p=Catalog.byId(id);return p!=null&&(!p.restricted||LocalAgeGate.allowsRestricted(this))?p:null;
    }
    private String[] visibleCategories(){
        if(LocalAgeGate.allowsRestricted(this))return Catalog.CATEGORIES;
        java.util.Set<String> visible=new java.util.LinkedHashSet<>();visible.add("全部分類");
        for(Catalog.Product p:visibleProducts())visible.add(p.category);return visible.toArray(new String[0]);
    }
    private List<Catalog.Product> visibleSelection(String query,int cat,int sort,boolean lowOnly){
        String[] visible=visibleCategories();String name=cat>0&&cat<visible.length?visible[cat]:null;
        int source=name==null?0:java.util.Arrays.asList(Catalog.CATEGORIES).indexOf(name);
        return visibleProductRows(Catalog.select(query,source,sort,lowOnly));
    }
    private List<Catalog.Product> visibleRecommendations(Catalog.Product seed,String goal){return visibleProductRows(Catalog.recommendations(seed,goal));}
    private List<SiteEvents.Offer> visibleOffers(SiteEvents store){
        if(LocalAgeGate.allowsRestricted(this))return store.offers();
        List<SiteEvents.Offer> visible=new ArrayList<>();for(SiteEvents.Offer o:store.offers())if(!o.restricted)visible.add(o);return visible;
    }
    private SiteEvents.Offer visibleOffer(String id){SiteEvents.Offer o=offers().find(id);return o!=null&&(!o.restricted||LocalAgeGate.allowsRestricted(this))?o:null;}
    private boolean live(){return Catalog.usingRemote();}
    private String priceWord(){return live()?"酷澎價":"範例價";}
    private void kickSync(){
        if(appPrefs().getInt("legal_version",0)<LEGAL_VERSION)return;
        if(Catalog.usingRemote())priceWatches.evaluate(visibleProducts(),cart.keySet());
        Sync.maybe(this,ok->{if(ok)onRemoteUpdated();});
    }
    private void onRemoteUpdated(){
        priceWatches.evaluate(visibleProducts(),cart.keySet());
        if(HOME.equals(screen.kind)||DEALS.equals(screen.kind)||DETAIL.equals(screen.kind)||CART.equals(screen.kind)||TOPIC.equals(screen.kind)||ALERTS.equals(screen.kind)||SEARCH.equals(screen.kind))renderHere();
    }
    private void openLink(Catalog.Product p){
        if (visibleProduct(p.id)==null)return;
        try{startActivity(new Intent(Intent.ACTION_VIEW,android.net.Uri.parse(p.link)));}
        catch(Exception e){toast("找不到可開啟連結的瀏覽器");}
    }
    private String syncStatus(){
        if(!live())return "尚未取得商品資料。連網後可重新同步，不顯示範例價格。";
        long t=Sync.lastSync(this);String at=t>0?new java.text.SimpleDateFormat("MM/dd HH:mm",java.util.Locale.getDefault()).format(new java.util.Date(t)):"未知";
        return "來源：酷澎（deals.yayalin.com），每小時同步。上次更新 "+at+"，共 "+visibleProducts().size()+" 件商品。";
    }
    private static String checkedAt(Catalog.Product p){
        if(p.checkedAt.isEmpty())return "尚無資料";
        try{return new java.text.SimpleDateFormat("MM/dd HH:mm",java.util.Locale.getDefault()).format(java.util.Date.from(java.time.Instant.parse(p.checkedAt)));}
        catch(Exception e){return p.checkedAt;}
    }
    static void checkTargetDrops(android.content.Context context){
        android.content.SharedPreferences targets=context.getSharedPreferences("local_target_prices",android.content.Context.MODE_PRIVATE);
        android.content.SharedPreferences sent=context.getSharedPreferences("local_target_notified",android.content.Context.MODE_PRIVATE);
        NotificationManager n=context.getSystemService(NotificationManager.class);
        for(java.util.Map.Entry<String,?> e:targets.getAll().entrySet()){
            Catalog.Product pr=Catalog.byId(e.getKey());if(pr==null||pr.restricted&&!LocalAgeGate.allowsRestricted(context))continue;
            int t;try{t=((Number)e.getValue()).intValue();}catch(Exception ex){continue;}
            if(t<=0||pr.price>t)continue;
            if(sent.getInt(e.getKey(),Integer.MAX_VALUE)==pr.price)continue;
            if(n==null||!n.areNotificationsEnabled())return;
            n.createNotificationChannel(new NotificationChannel(DROP_CHANNEL,"到價提醒",NotificationManager.IMPORTANCE_DEFAULT));
            NotificationChannel ch=n.getNotificationChannel(DROP_CHANNEL);if(ch==null||ch.getImportance()==NotificationManager.IMPORTANCE_NONE)return;
            Intent open=new Intent(context,MainActivity.class);open.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP);
            android.app.PendingIntent tap=android.app.PendingIntent.getActivity(context,0,open,android.app.PendingIntent.FLAG_UPDATE_CURRENT|android.app.PendingIntent.FLAG_IMMUTABLE);
            Notification msg=new Notification.Builder(context,DROP_CHANNEL).setSmallIcon(R.drawable.notification_price)
                    .setContentTitle("達到目標價").setContentText(pr.name+" 現在 "+money(pr.price)+"，低於目標 "+money(t))
                    .setContentIntent(tap).setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).build();
            try{n.notify(e.getKey().hashCode(),msg);sent.edit().putInt(e.getKey(),pr.price).apply();}
            catch(SecurityException ignored){return;}
        }
    }
    private View buildLegal(){
        ScrollView s=page();LinearLayout p=column(s);
        boolean terms="terms".equals(screen.legal);
        addWithMargin(p,heading(terms?"服務條款":"隱私權政策",24),0,6);
        String officialUrl=terms?Legal.TERMS_URL:Legal.PRIVACY_URL;
        TextView official=action(terms?"開啟網站上的使用條款":"開啟網站上的隱私權政策",palette.cream,()->{
            try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(officialUrl)));}
            catch(android.content.ActivityNotFoundException e){Toast.makeText(this,"沒有可開啟連結的瀏覽器",Toast.LENGTH_SHORT).show();}
        });
        addWithMargin(p,official,0,12);
        for(String[] sec:(terms?Legal.TERMS:Legal.PRIVACY)){
            addWithMargin(p,heading(sec[0],16),0,4);
            addWithMargin(p,label(sec[1],13,palette.muted,Typeface.NORMAL),0,12);
        }
        return s;
    }

    // ---------- 設定 ----------

    private SharedPreferences prefs() {
        return getSharedPreferences("tools", MODE_PRIVATE);
    }

    /** 正規化手機條碼：接受 /ABC1234 或 ABC1234，回傳大寫含斜線；不合法回傳 null。 */
    static String normalizeCarrier(String raw) {
        if (raw == null) return null;
        String s = raw.trim().toUpperCase(Locale.US);
        if (!s.startsWith("/")) s = "/" + s;
        if (s.length() != 8) return null;
        for (int i = 1; i < 8; i++) {
            char c = s.charAt(i);
            boolean ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z')
                    || c == '.' || c == '+' || c == '-';
            if (!ok) return null;
        }
        return s;
    }

    private File bgFile() {
        return new File(getFilesDir(), "card_bg.jpg");
    }

    private void openSetting(SettingsArea area){Screen next=new Screen(SETTING);next.area=area;open(next);}
    private View buildSettingsHome(){
        ScrollView scroll=page();LinearLayout body=column(scroll);
        settingsGroup(body,"個人",SettingsArea.ACCOUNT,SettingsArea.APPEARANCE,SettingsArea.PRIVACY);
        settingsGroup(body,"App 使用",SettingsArea.LEDGER,SettingsArea.NOTIFICATIONS,SettingsArea.RECOMMENDATIONS);
        settingsGroup(body,"資料與工具",SettingsArea.DATA,SettingsArea.CARRIER,SettingsArea.SUPPORT);
        addWithMargin(body,action("年齡設定",palette.card,()->{pendingBirth=null;open(new Screen(AGE));}),0,12);
        return scroll;
    }
    private void settingsGroup(LinearLayout body,String title,SettingsArea... areas){
        addWithMargin(body,heading(title,19),4,8);
        LinearLayout group=hard(palette.card,12);
        for(int i=0;i<areas.length;i++){
            SettingsArea area=areas[i];LinearLayout item=row();item.setMinimumHeight(dp(54));item.setPadding(dp(3),dp(3),dp(3),dp(3));
            ImageView badge=icon(area.icon,palette.ink);badge.setPadding(dp(7),dp(7),dp(7),dp(7));badge.setBackground(shape(palette.cream,0,12));
            item.addView(badge,new LinearLayout.LayoutParams(dp(39),dp(39)));hspace(item,9);
            LinearLayout titles=vertical();titles.addView(heading(area.label,16));titles.addView(caption(area.detail));weight(item,titles);
            item.addView(icon(R.drawable.smk_arrow,palette.muted),new LinearLayout.LayoutParams(dp(18),dp(18)));
            item.setBackground(ripple(palette.card,0,10));item.setContentDescription("設定："+area.label+"，"+area.detail);item.setOnClickListener(v->openSetting(area));
            group.addView(item);
            if(i+1<areas.length){View separator=new View(this);separator.setBackgroundColor(palette.border);LinearLayout.LayoutParams rule=new LinearLayout.LayoutParams(-1,dp(1));rule.leftMargin=dp(51);group.addView(separator,rule);}
        }
        addWithMargin(body,group,0,14);
    }
    private View buildSetting(){
        ScrollView scroll=page();LinearLayout body=column(scroll);
        if(screen.area==SettingsArea.CARRIER){buildCarrierSettings(body);return scroll;}
        LinearLayout card=hard(palette.card,15);
        switch(screen.area){
            case ACCOUNT:
                populateAccount(card);break;
            case APPEARANCE: {
                addWithMargin(card,heading("App 外觀",17),0,8);
                AppAppearance.Mode selected=AppAppearance.mode(this);
                for(AppAppearance.Mode mode:AppAppearance.Mode.values()){
                    TextView choice=action(mode.label,mode==selected?palette.yellow:palette.card,()->{
                        AppAppearance.preferences(this).edit().putString("mode",mode.name()).apply();
                        getDelegate().setLocalNightMode(mode.delegate);renderHere();
                    });choice.setSelected(mode==selected);addWithMargin(card,choice,0,6);
                }
                addWithMargin(card,caption("只改這支 Android 手機上的 App。桌面小工具的樣式另在「手機載具」設定。"),3,9);
                divider(card);
                addWithMargin(card,settingSwitch("減少動畫效果",AppAppearance.reduced(this),enabled->AppAppearance.preferences(this).edit().putBoolean("reduce",enabled).apply()),0,5);
                card.addView(caption("開啟後不播放裝飾性彈跳和過場。"));break;
            }
            case PRIVACY:
                buildLockSettings(card);break;
            case LEDGER: {
                addWithMargin(card,heading("常用記帳分類",17),0,6);
                String[] options=new String[CATS.length+1];options[0]="未設定";System.arraycopy(CATS,0,options,1,CATS.length);
                String selected=appPrefs().getString("quick_category","");
                addWithMargin(card,action(selected.isEmpty()?"未設定":selected,palette.cream,()->{
                    int current=Math.max(0,java.util.Arrays.asList(options).indexOf(selected));
                    new AlertDialog.Builder(this).setTitle("常用記帳分類").setSingleChoiceItems(options,current,(dialog,index)->{
                        appPrefs().edit().putString("quick_category",index==0?"":options[index]).apply();dialog.dismiss();renderHere();
                    }).setNegativeButton("取消",null).show();
                }),0,7);
                card.addView(caption("設定後，這個分類會排在手勢記帳的第一格。"));
                divider(card);addWithMargin(card,heading("每月網購預算",17),0,7);
                addWithMargin(card,action(budget()>0?money(budget()):"未設定",palette.cream,this::editBudget),0,5);break;
            }
            case NOTIFICATIONS:
                addWithMargin(card,settingSwitch("降價自動通知",priceWatches.enabled(),on->{priceWatches.setEnabled(on);if(on)askPriceNotificationPermission();}),0,5);
                addWithMargin(card,caption("購物車和看過的商品降價時提醒；在商品頁開啟關注則漲跌都提醒。同步價格時檢查，凌晨的提醒會延後。"),0,6);
                if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
                    addWithMargin(card,action("允許價格通知",palette.card,this::askPriceNotificationPermission),0,5);
                divider(card);
                addWithMargin(card,settingSwitch("每天提醒我記帳",LedgerReminder.enabled(this),enabled->{
                    LedgerReminder.enabled(this,enabled);LedgerReminder.update(this,store.all(),true);if(enabled)askPriceNotificationPermission();
                }),0,5);
                addWithMargin(card,caption("依這支手機的活躍時段推估，不上傳。Android 可能因省電設定延後提醒。"),0,5);
                if(Sync.isTest())addWithMargin(card,action("到價提醒 · 本機試設",palette.cream,()->open(new Screen(ALERTS))),0,5);break;
            case RECOMMENDATIONS:
                addWithMargin(card,heading("首頁與好康偏好",17),0,7);
                card.addView(caption("決定首頁先顯示的內容，設定只會保留在這支手機。"));
                addWithMargin(card,action("調整首頁偏好",palette.cream,()->open(newPreferences())),8,5);
                int topic=appPrefs().getInt("featured_topic",-1), sort=appPrefs().getInt("browse_preference",0);
                addWithMargin(card,action("逛好康首選："+(topic>=0&&topic<Catalog.TOPICS.length?Catalog.TOPICS[topic]:"未設定"),palette.card,()->choosePref("逛好康首選",Catalog.TOPICS,topic,"featured_topic",-1)),0,6);
                addWithMargin(card,action("商品排序："+RecommendationPolicy.SORT[Math.min(2,Math.max(0,sort))],palette.card,()->choosePref("商品排序",java.util.Arrays.copyOfRange(RecommendationPolicy.SORT,1,3),sort-1,"browse_preference",0)),0,6);
                addWithMargin(card,action("重新回答偏好問答",palette.peach,()->open(newPreferences())),0,5);break;
            case DATA:
                addWithMargin(card,heading("這支手機上的資料",17),0,6);
                addWithMargin(card,caption("記帳、購物車、載具與 App 設定存於這支手機。App 用來安排提醒的活躍時段不上傳。"),0,8);
                addWithMargin(card,legalEntry("隱私權政策","資料怎麼存、會不會上傳",R.drawable.smk_guide,"privacy"),0,6);
                addWithMargin(card,legalEntry("服務條款","服務範圍與分潤連結",R.drawable.smk_book,"terms"),0,6);
                divider(card);addWithMargin(card,heading("商品資料",17),0,6);addWithMargin(card,caption(syncStatus()),0,7);
                addWithMargin(card,action("立即同步價格",palette.cream,()->Sync.now(this,ok->{
                    if(isFinishing()||isDestroyed())return;
                    toast(ok?"已更新商品與價格":"這次同步沒有成功，稍後再試");
                    if(ok){onRemoteUpdated();if(SETTING.equals(screen.kind)&&screen.area==SettingsArea.DATA)renderHere();}
                })),0,5);break;
            case SUPPORT:
                addWithMargin(card,action("問題回報",palette.card,()->{Screen next=new Screen(FEEDBACK);open(next);loadReports(next);}),0,6);
                addWithMargin(card,action("常見問題",palette.card,()->open(new Screen(FAQ))),0,6);
                LinearLayout about=row();ImageView pig=new ImageView(this);pig.setImageResource(R.drawable.smk_piggy_badge);
                pig.setContentDescription("存錢小豬吉祥物");about.addView(pig,new LinearLayout.LayoutParams(dp(54),dp(54)));hspace(about,10);
                LinearLayout words=vertical();words.addView(heading("省錢屁孩",18));words.addView(caption("找好康、追降價，也記下日常開銷。"));weight(about,words);
                divider(card);card.addView(about);addWithMargin(card,caption("購買按鈕可能開啟酷澎分潤連結。版本 "+BuildConfig.VERSION_NAME+"（"+BuildConfig.VERSION_CODE+"）"),6,5);break;
            default:break;
        }
        addWithMargin(body,card,0,12);return scroll;
    }
    private void buildCarrierSettings(LinearLayout col){
        Theme theme=Theme.current(prefs());
        buildCarrierCard(col,theme);buildStyleCard(col,theme);buildShareCard(col);
        LinearLayout setup=hard(palette.card,16);
        addWithMargin(setup,heading("主畫面小工具",17),0,7);
        addWithMargin(setup,caption("長按 Android 主畫面空白處，從「小工具」加入「手機載具條碼」。看得到你主畫面的人也能看見條碼。"),0,8);
        androidx.appcompat.widget.SwitchCompat show=new androidx.appcompat.widget.SwitchCompat(this);
        show.setText("在主畫面顯示條碼");show.setTextColor(palette.ink);show.setMinHeight(dp(50));
        show.setChecked(prefs().getBoolean(CarrierWidget.ENABLED,false));
        show.setOnCheckedChangeListener((v,on)->{prefs().edit().putBoolean(CarrierWidget.ENABLED,on).apply();CarrierWidget.refresh(this);if(on&&prefs().getString("carrier",null)==null)toast("先存載具，主畫面才會顯示條碼");});
        setup.addView(show);
        addWithMargin(setup,heading("桌面小工具外觀",16),8,4);
        addWithMargin(setup,caption("選你喜歡的風格，桌面會更新。條碼區固定白底黑條，底圖不會蓋到條碼。"),0,9);
        for(CarrierWidget.Skin o:CarrierWidget.Skin.values())addWithMargin(setup,widgetSkinPicker(o),0,6);
        addWithMargin(setup,action("從手機選照片當底圖",palette.card,this::pickWidgetPhoto),5,5);
        if(CarrierWidget.photoFile(this).isFile())addWithMargin(setup,action("移除小工具照片",palette.cream,()->{
            if(CarrierWidget.photoFile(this).delete()){CarrierWidget.refresh(this);renderHere();}else toast("沒有移除成功，請再試一次");
        }),0,5);
        addWithMargin(setup,caption("可用內建底圖，或換自己的照片。照片只留手機，不會上傳。小工具太窄時請在桌面拉大。"),4,0);
        addWithMargin(col,setup,0,14);

    }
    private androidx.appcompat.widget.SwitchCompat settingSwitch(String title,boolean selected,java.util.function.Consumer<Boolean> changed){
        androidx.appcompat.widget.SwitchCompat view=new androidx.appcompat.widget.SwitchCompat(this);
        view.setText(title);view.setTextColor(palette.ink);view.setMinHeight(dp(48));view.setChecked(selected);
        view.setOnCheckedChangeListener((viewButton,enabled)->changed.accept(enabled));return view;
    }
    private void editBudget(){
        ScrollView scroll=page();LinearLayout form=column(scroll);EditText entry=targetField(budget());
        entry.setHint("台幣整數，留空表示不設定");addWithMargin(form,entry,0,8);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle("每月網購預算").setView(scroll).setNegativeButton("取消",null).setPositiveButton("儲存",null).create();
        dialog.show();dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String raw=entry.getText().toString().trim();
            if(!raw.isEmpty()&&(!raw.matches("[0-9]{1,7}")||Integer.parseInt(raw)==0)){entry.setError("請填大於 0 的台幣整數，或留空");return;}
            appPrefs().edit().putInt("shopping_budget",raw.isEmpty()?0:Integer.parseInt(raw)).apply();dialog.dismiss();renderHere();
        });
    }
    private String[] orderedExpenseCategories(){
        String first=appPrefs().getString("quick_category","");
        if(!java.util.Arrays.asList(CATS).contains(first))return CATS.clone();
        return java.util.stream.Stream.concat(java.util.stream.Stream.of(first),java.util.Arrays.stream(CATS).filter(cat->!cat.equals(first))).toArray(String[]::new);
    }
    private View buildFaq(){
        ScrollView scroll=page();LinearLayout body=column(scroll);
        String[][] items={{"記帳資料存在哪裡？","記帳只存在這支手機。清除 App 資料或解除安裝會一併移除。"},
            {"降價通知怎麼運作？","同步後，購物車與看過的商品降價時會提醒；商品頁可單獨開啟漲跌通知。"},
            {"實際售價怎麼看？","在商品頁點「前往購買」。實際價格與庫存以商家為準，部分連結為分潤連結。"},
            {"回顧去哪裡看？","在「記帳」開每週回顧，或在週、月、年統計中選該期間的回顧。"},
            {"手機載具小工具安全嗎？","只有手動開啟才會在桌面顯示。看得到主畫面的人也看得到條碼。"}};
        for(String[] entry:items){LinearLayout card=hard(palette.card,12);card.addView(heading(entry[0],15));addWithMargin(card,caption(entry[1]),5,1);addWithMargin(body,card,0,9);}
        return scroll;
    }

    FeedbackRepository createFeedbackRepository(){
        return new FeedbackRepository(new EncryptedJsonVault(getApplicationContext(),"feedback-v1"),MemberTransport::send);
    }
    String memberAudience(){
        if(BuildConfig.DEBUG||BuildConfig.SMK_ISOLATED)return "";
        return BuildConfig.SMK_WEB_CLIENT_ID;
    }
    MemberRepository createMemberRepository(){return new MemberRepository(memberAudience(),MemberTransport::send,java.time.Instant::now);}
    GoogleAccountPicker createGooglePicker(){return new GoogleAccountPicker();}
    boolean reviewConfigured(){return !BuildConfig.DEBUG&&!BuildConfig.SMK_ISOLATED;}
    private boolean memberConfigured(){return MemberRepository.clientId(memberAudience());}
    private void startGuestGate(){screen=new Screen((memberConfigured()||reviewConfigured())?LOGIN:INTRO);render();}
    private void beginGuestPreferences(){screen=new Screen(INTRO);render();}
    private View buildLogin(){
        ScrollView view=page();LinearLayout col=column(view);Screen owner=screen;
        LinearLayout hero=hard(palette.peach,20);addWithMargin(hero,heading("省錢屁孩",27),0,8);
        addWithMargin(hero,caption("不登入也能記帳、使用購物車和看好康。Google 登入用來管理會員基本資料與刪除帳號。"),0,10);
        TextView sign=action(owner.memberBusy?"正在登入…":"使用 Google 登入",palette.yellow,()->beginGoogle(owner,false));sign.setEnabled(!owner.memberBusy);
        if(memberConfigured())addWithMargin(hero,sign,0,7);
        appendReviewerLogin(hero,owner);
        addWithMargin(hero,action("先不登入，直接開始",palette.card,()->{cancelGoogleAttempt();beginGuestPreferences();}),0,6);
        if(owner.memberNotice!=null)addWithMargin(hero,banner(owner.memberNotice),4,4);
        addWithMargin(col,hero,14,10);return view;
    }
    private void populateAccount(LinearLayout card){
        Screen owner=screen;MemberRepository.Session session=membership.current();
        addWithMargin(card,heading("會員帳號",17),0,7);
        if(session==null){
            if(memberConfigured()){
                TextView sign=action(owner.memberBusy?"正在登入…":"使用 Google 登入",palette.yellow,()->beginGoogle(owner,false));
                sign.setEnabled(!owner.memberBusy);addWithMargin(card,sign,0,8);
            }else addWithMargin(card,banner("這個版本尚未設定 Android Google 登入。"),0,7);
            appendReviewerLogin(card,owner);
            card.addView(caption("不登入也能記帳、看好康及使用購物車。"));
        }else{
            addWithMargin(card,heading(session.label,16),0,7);
            addWithMargin(card,caption(session.review?"這是獨立的審查空間。請使用範例資料，不會存入正式會員帳號。":"只有你選填並儲存的會員基本資料會同步。記帳、購物車、推薦偏好和使用習慣不會傳到會員服務。"),0,9);
            addWithMargin(card,action("基本資料",palette.card,()->open(new Screen(MEMBER_PROFILE))),0,6);
            addWithMargin(card,action("登出",palette.cream,()->{
                cancelGoogleAttempt();MemberRepository.Session old=membership.signOut();if(old!=null&&!old.review)googlePicker.clear(this);
                MEMBER_IO.execute(()->membership.revoke(old));owner.memberNotice="已登出這支手機。";redrawMember(owner);
            }),0,5);
        }
        if(owner.memberNotice!=null)addWithMargin(card,banner(owner.memberNotice),5,6);
        divider(card);addWithMargin(card,action("申請刪除帳號",palette.card,()->open(new Screen(MEMBER_DELETION))),0,5);
    }
    private void appendReviewerLogin(LinearLayout parent,Screen owner){
        if(!reviewConfigured())return;
        TextView button=action("審查用登入",palette.card,()->showReviewerLogin(owner,false));
        button.setEnabled(!owner.memberBusy);addWithMargin(parent,button,0,7);
    }
    private void showReviewerLogin(Screen owner,boolean reauth){
        if(!reviewConfigured()||reviewDialog!=null||owner!=screen||owner.memberBusy||memberAttempt!=null||LOCK_SESSION.locked(appLock.enabled()))return;
        LinearLayout fields=vertical();fields.setPadding(dp(22),dp(4),dp(22),dp(18));
        fields.addView(caption("僅供 Google Play 審查。請使用審查說明提供的帳號與密碼。"));
        EditText username=reviewCredential("審查帳號",false),password=reviewCredential("審查密碼",true);
        fields.addView(username);fields.addView(password);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle(reauth?"重新驗證審查帳號":"審查用登入").setView(fields).create();
        reviewDialog=dialog;
        dialog.setOnDismissListener(d->{if(reviewDialog==dialog)reviewDialog=null;password.getText().clear();username.getText().clear();});
        TextView submit=action("登入",palette.yellow,()->{
            String account=username.getText().toString().trim();
            if(account.isEmpty()){username.setError("請輸入審查帳號");return;}
            if(password.getText().length()==0){password.setError("請輸入審查密碼");return;}
            if(owner!=screen||owner.memberBusy||memberAttempt!=null||LOCK_SESSION.locked(appLock.enabled())){dialog.dismiss();return;}
            MemberRepository.Attempt attempt;
            try{attempt=membership.beginReview(reauth);}catch(Exception error){dialog.dismiss();owner.memberNotice=memberProblem(error);redrawMember(owner);return;}
            String credential=password.getText().toString();dialog.dismiss();
            owner.memberBusy=true;owner.memberNotice=null;memberAuthOwner=owner;memberAttempt=attempt;redrawMember(owner);
            MEMBER_IO.execute(()->{
                MemberRepository.Session verified=null;String issue=null;
                try{verified=membership.finishReview(attempt,account,credential);}catch(Exception error){issue=reviewSignInProblem(error,reauth);membership.abandon(attempt);}
                completeMemberAuth(owner,attempt,verified,issue,reauth);
            });
        });
        addWithMargin(fields,submit,0,9);
        addWithMargin(fields,action("取消",palette.card,dialog::dismiss),0,0);
        if(dialog.getWindow()!=null)dialog.getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
        dialog.show();
    }
    private EditText reviewCredential(String label,boolean secret){
        EditText field=new EditText(this);field.setSingleLine(true);field.setHint(label);field.setContentDescription(label);
        field.setInputType(android.text.InputType.TYPE_CLASS_TEXT|(secret?android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD:android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS));
        field.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(secret?256:128)});
        field.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO);field.setSaveEnabled(false);
        field.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);return field;
    }
    private static String reviewSignInProblem(Exception error,boolean reauth){
        MemberRepository.Failure failure=error instanceof MemberRepository.Failure?(MemberRepository.Failure)error:null;
        if(failure!=null){
            if(failure.status==401||failure.status==400||"invalid_review_credentials".equals(failure.code))
                return reauth?"需要重新驗證審查帳號。請核對審查說明中的帳號與密碼。":"無法登入。請核對審查說明中的帳號與密碼。";
            if(failure.status==429)return reauth?"需要重新驗證審查帳號。嘗試次數過多，請稍後再試。":"嘗試次數過多，請稍後再試。";
        }
        return reauth?"需要重新驗證審查帳號。請稍後再試。":"審查登入目前未完成，請稍後再試。";
    }
    private void cancelGoogleAttempt(){
        MemberRepository.Attempt pending=memberAttempt;Screen owner=memberAuthOwner;android.os.CancellationSignal signal=googleCancellation;
        googleCancellation=null;memberAttempt=null;memberAuthOwner=null;
        if(owner!=null)owner.memberBusy=false;
        if(pending!=null&&membership!=null)membership.abandon(pending);
        if(signal!=null)signal.cancel();
    }
    private void redrawMember(Screen owner){if(screen==owner&&!isDestroyed()&&!isFinishing())renderHere();}
    private boolean googleStill(Screen owner,MemberRepository.Attempt attempt){return owner==memberAuthOwner&&attempt==memberAttempt&&owner==screen&&!isDestroyed()&&!isFinishing();}
    private void beginGoogle(Screen owner,boolean reauth){
        if(owner!=screen||owner.memberBusy||memberAttempt!=null||!memberConfigured()||LOCK_SESSION.locked(appLock.enabled()))return;
        final MemberRepository.Attempt attempt;
        try{attempt=membership.begin(reauth);}catch(Exception failure){owner.memberNotice=memberProblem(failure);redrawMember(owner);return;}
        owner.memberBusy=true;owner.memberNotice=null;memberAuthOwner=owner;memberAttempt=attempt;
        android.os.CancellationSignal cancellation=new android.os.CancellationSignal();googleCancellation=cancellation;
        redrawMember(owner);
        MEMBER_IO.execute(()->{
            MemberRepository.Challenge challenge=null;String problem=null;
            try{challenge=membership.challenge(attempt);}catch(Exception e){problem=memberProblem(e);}
            MemberRepository.Challenge ready=challenge;String error=problem;
            runOnUiThread(()->{
                if(!googleStill(owner,attempt))return;
                if(ready==null){cancelGoogleAttempt();owner.memberNotice=error;redrawMember(owner);return;}
                if(!activityForeground||LOCK_SESSION.locked(appLock.enabled())){
                    cancelGoogleAttempt();owner.memberNotice="沒有開啟 Google 登入，可回到 App 後再試。";redrawMember(owner);return;
                }
                googlePicker.request(this,memberAudience(),ready.nonce,cancellation,(proof,outcome)->{
                    if(!googleStill(owner,attempt))return;
                    if(proof==null){
                        cancelGoogleAttempt();owner.memberNotice="no_account".equals(outcome)?"這支手機沒有可用的 Google 帳號。":"cancelled".equals(outcome)?"沒有完成 Google 登入。":"目前無法使用 Google 登入，請稍後再試。";
                        redrawMember(owner);return;
                    }
                    MEMBER_IO.execute(()->finishGoogle(owner,attempt,ready,proof,reauth));
                });
            });
        });
    }
    private void finishGoogle(Screen owner,MemberRepository.Attempt attempt,MemberRepository.Challenge challenge,String proof,boolean reauth){
        MemberRepository.Session verified=null;String issue=null;
        try{verified=membership.finish(attempt,challenge,proof);}catch(Exception error){issue=memberProblem(error);membership.abandon(attempt);}
        completeMemberAuth(owner,attempt,verified,issue,reauth);
    }
    private void completeMemberAuth(Screen owner,MemberRepository.Attempt attempt,MemberRepository.Session issued,String problem,boolean reauth){
        runOnUiThread(()->{
            if(!googleStill(owner,attempt)){
                if(issued!=null&&membership.current()==issued){membership.signOut();MEMBER_IO.execute(()->membership.revoke(issued));}
                return;
            }
            owner.memberBusy=false;memberAttempt=null;memberAuthOwner=null;googleCancellation=null;
            owner.memberNotice=issued==null?problem:reauth?(issued.review?"已重新驗證審查帳號。請再次確認才送出申請。":"已重新驗證同一個 Google 帳號。請再次確認才送出申請。"):null;
            if(issued!=null&&LOGIN.equals(owner.kind)){beginGuestPreferences();return;}
            if(issued!=null&&(MEMBER_PROFILE.equals(owner.kind)||MEMBER_DELETION.equals(owner.kind))){
                owner.memberLoaded=false;owner.memberBinding=null;
            }
            redrawMember(owner);
        });
    }
    private static String memberProblem(Exception error){
        String code=error instanceof MemberRepository.Failure?((MemberRepository.Failure)error).code:"";
        int status=error instanceof MemberRepository.Failure?((MemberRepository.Failure)error).status:0;
        if("account_mismatch".equals(code))return "請選擇原本登入的同一個 Google 帳號。";
        if("reauth_required".equals(code))return "需要再次驗證同一個 Google 帳號。驗證不會自動送出申請。";
        if("invalid_gender".equals(code))return "性別欄請用一行文字，最多 32 個字。";
        if("invalid_birth_date".equals(code))return "生日必須是有效的日期，且不能晚於今天。";
        if("invalid_occupation".equals(code))return "請從清單選擇職業，或留空。";
        if("stale_deletion".equals(code))return "這筆申請已變更，或超過可取消時間。請重新查詢。";
        if("invalid_proof".equals(code)||"expired_challenge".equals(code)||"invalid_google_proof".equals(code))return "Google 驗證沒有完成，請重新登入。";
        if(status==401||"session_changed".equals(code))return "登入已失效，請重新登入後再試。";
        if(status==404||status==503)return "會員服務目前無法使用，請稍後再試。";
        return "沒有收到成功回覆。請重新查詢，不會自動重送變更。";
    }
    private boolean memberGate(LinearLayout body,Screen route,MemberRepository.Session session){
        if(route.memberNotice!=null)addWithMargin(body,banner(route.memberNotice),0,8);
        if(session!=null){
            if(route.memberSubject!=null&&!route.memberSubject.equals(session.subject)){
                route.expiryObserved=false;route.clearOccupation=false;route.memberNotice=null;
            }
            route.memberSubject=session.subject;return false;
        }
        route.memberBinding=null;route.memberLoaded=false;route.memberProfile=null;route.memberDraft=null;route.profileConflict=null;
        route.deletion=null;
        addWithMargin(body,caption("先用要管理的 Google 帳號登入。"),0,8);
        if(memberConfigured()){
            TextView button=action(route.memberBusy?"正在登入…":"使用 Google 登入",palette.yellow,()->beginGoogle(route,false));button.setEnabled(!route.memberBusy);addWithMargin(body,button,0,7);
        }else addWithMargin(body,banner("這個版本尚未設定 Android Google 登入。"),0,8);
        appendReviewerLogin(body,route);
        return true;
    }
    private View buildMemberProfile(){
        Screen owner=screen;ScrollView view=page();LinearLayout col=column(view);MemberRepository.Session session=membership.current();
        if(memberGate(col,owner,session))return view;
        addWithMargin(col,caption("目前帳號："+session.label),0,7);
        if(owner.memberBinding!=session){owner.memberBinding=session;owner.memberLoaded=false;owner.memberProfile=null;owner.memberDraft=null;owner.profileConflict=null;owner.clearOccupation=false;}
        if(owner.memberProfile==null){
            if(!owner.memberLoaded&&!owner.memberBusy)col.post(()->{if(screen==owner&&!owner.memberLoaded)loadMember(owner,session,false);});
            addWithMargin(col,caption(owner.memberBusy||!owner.memberLoaded?"正在讀取基本資料…":"還沒有取得這個帳號的基本資料。"),0,8);
            if(owner.memberLoaded&&!owner.memberBusy)addWithMargin(col,action("重新讀取",palette.card,()->loadMember(owner,session,false)),0,8);
            return view;
        }
        MemberRepository.Profile base=owner.memberProfile;MemberRepository.Fields form=owner.memberDraft;
        LinearLayout card=hard(palette.card,14);
        addWithMargin(card,caption("只有按下儲存才會同步下列選填欄位。帳本與購物車不會同步。"),0,7);
        addWithMargin(card,heading("性別（選填）",16),3,4);
        EditText gender=new EditText(this);gender.setSingleLine(true);gender.setSaveEnabled(false);gender.setTextColor(palette.ink);
        gender.setHint("可自行填寫，或留空");gender.setContentDescription("性別，選填");gender.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        gender.setFilters(new InputFilter[]{new InputFilter.LengthFilter(64)});gender.setText(form.gender==null?"":form.gender);gender.setEnabled(!owner.memberBusy&&owner.profileConflict==null);
        addWithMargin(card,gender,0,7);
        gender.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence text,int start,int count,int after){}
            public void onTextChanged(CharSequence text,int start,int before,int count){String value=text.toString().trim();MemberRepository.Fields draft=owner.memberDraft;owner.memberDraft=new MemberRepository.Fields(value.isEmpty()?null:value,draft.birthDate,draft.occupation);}
            public void afterTextChanged(Editable edited){}
        });
        addWithMargin(card,heading("生日（選填）",16),3,5);
        LinearLayout date=row();TextView selectDate=action(form.birthDate==null?"選擇生日":form.birthDate,palette.card,()->chooseBirthday(owner));
        selectDate.setEnabled(!owner.memberBusy&&owner.profileConflict==null);weight(date,selectDate);
        if(form.birthDate!=null){hspace(date,7);TextView clear=action("清除生日",palette.cream,()->{MemberRepository.Fields value=owner.memberDraft;owner.memberDraft=new MemberRepository.Fields(value.gender,null,value.occupation);redrawMember(owner);});clear.setEnabled(!owner.memberBusy&&owner.profileConflict==null);date.addView(clear);}
        addWithMargin(card,date,0,8);
        addWithMargin(card,heading("職業（選填）",16),3,4);
        int chosen=java.util.Arrays.asList(MemberRepository.OCCUPATIONS).indexOf(form.occupation);
        TextView occupation=action(chosen<0?"未設定":MemberRepository.OCCUPATION_LABELS[chosen],palette.card,()->chooseOccupation(owner));
        occupation.setEnabled(!owner.memberBusy&&owner.profileConflict==null);addWithMargin(card,occupation,0,8);
        if(base.occupationNeedsReview){
            addWithMargin(card,caption("網站有一個舊的職業欄位。留空會保留舊值，除非你選擇清除。"),0,6);
            if(form.occupation==null&&owner.profileConflict==null)addWithMargin(card,settingSwitch("清除網站上的舊值",owner.clearOccupation,on->owner.clearOccupation=on),0,5);
        }
        if(owner.profileConflict!=null){
            addWithMargin(card,banner("其他裝置已更新。先核對網站欄位與這次修改，再決定保留哪一版；不會自動儲存。"),0,9);
            addWithMargin(card,action("比較兩個版本",palette.yellow,()->showProfileConflict(owner)),0,7);
        }else{
            TextView save=action(owner.memberBusy?"儲存中…":"儲存基本資料",palette.yellow,()->{
                if(owner.memberBusy)return;
                if(owner.clearOccupation&&owner.memberDraft.occupation==null){new AlertDialog.Builder(this).setTitle("清除網站上的舊職業？")
                    .setMessage("確認後才會清除這個帳號的舊職業欄位。其他欄位依目前表單儲存。")
                    .setNegativeButton("取消",null).setPositiveButton("確認儲存",(d,w)->saveProfile(owner,session)).show();}
                else saveProfile(owner,session);
            });save.setEnabled(!owner.memberBusy);addWithMargin(card,save,0,5);
        }
        addWithMargin(col,card,0,10);return view;
    }
    private void chooseBirthday(Screen owner){
        java.time.LocalDate today=java.time.LocalDate.now(MemberRepository.TAIPEI);
        String value=owner.memberDraft.birthDate;java.time.LocalDate existing=value==null?today.minusYears(25):java.time.LocalDate.parse(value);
        DatePickerDialog picker=new DatePickerDialog(this,(v,year,month,day)->{
            if(screen!=owner||owner.memberDraft==null)return;
            MemberRepository.Fields fields=owner.memberDraft;
            owner.memberDraft=new MemberRepository.Fields(fields.gender,java.time.LocalDate.of(year,month+1,day).toString(),fields.occupation);redrawMember(owner);
        },existing.getYear(),existing.getMonthValue()-1,existing.getDayOfMonth());
        Calendar ceiling=Calendar.getInstance();ceiling.set(today.getYear(),today.getMonthValue()-1,today.getDayOfMonth(),23,59,59);
        Calendar floor=Calendar.getInstance();floor.set(1900,0,1,0,0,0);picker.getDatePicker().setMinDate(floor.getTimeInMillis());picker.getDatePicker().setMaxDate(ceiling.getTimeInMillis());picker.show();
    }
    private void chooseOccupation(Screen owner){
        String[] labels=new String[MemberRepository.OCCUPATION_LABELS.length+1];labels[0]="未設定";System.arraycopy(MemberRepository.OCCUPATION_LABELS,0,labels,1,MemberRepository.OCCUPATION_LABELS.length);
        int old=java.util.Arrays.asList(MemberRepository.OCCUPATIONS).indexOf(owner.memberDraft.occupation)+1;
        new AlertDialog.Builder(this).setTitle("選擇職業").setSingleChoiceItems(labels,old,(dialog,choice)->{
            if(screen==owner&&owner.memberDraft!=null){MemberRepository.Fields fields=owner.memberDraft;owner.memberDraft=new MemberRepository.Fields(fields.gender,fields.birthDate,choice==0?null:MemberRepository.OCCUPATIONS[choice-1]);if(choice!=0)owner.clearOccupation=false;redrawMember(owner);}
            dialog.dismiss();
        }).setNegativeButton("取消",null).show();
    }
    private void showProfileConflict(Screen owner){
        MemberRepository.Profile base=owner.memberProfile, latest=owner.profileConflict;MemberRepository.Fields draft=owner.memberDraft;
        if(base==null||latest==null||draft==null)return;
        MemberRepository.Merge merge=MemberRepository.merge(base,draft,latest);
        StringBuilder preview=new StringBuilder();String[] fields={"性別","生日","職業"};
        for(int i=0;i<3;i++){
            preview.append(fields[i]).append("\n網站：").append(profileLabel(latest.fields.at(i),i)).append("\n這次修改：").append(profileLabel(merge.keepingEdits.at(i),i)).append("\n\n");
        }
        new AlertDialog.Builder(this).setTitle("比較基本資料欄位").setMessage(preview.toString().trim())
            .setNeutralButton("稍後處理",null).setNegativeButton("衝突欄位用網站值",(d,w)->applyProfileMerge(owner,latest,merge.keepingServer))
            .setPositiveButton("保留這次修改",(d,w)->applyProfileMerge(owner,latest,merge.keepingEdits)).show();
    }
    private static String profileLabel(String value,int field){
        if(value==null)return "未設定";
        if(field!=2)return value;
        int choice=java.util.Arrays.asList(MemberRepository.OCCUPATIONS).indexOf(value);return choice>=0?MemberRepository.OCCUPATION_LABELS[choice]:"待確認";
    }
    private void applyProfileMerge(Screen owner,MemberRepository.Profile latest,MemberRepository.Fields keep){
        if(screen!=owner||owner.profileConflict!=latest)return;
        owner.memberProfile=latest;owner.memberDraft=keep;owner.profileConflict=null;owner.clearOccupation=false;
        owner.memberNotice="已套用到這支手機上的編輯畫面，還沒儲存到網站。";redrawMember(owner);
    }
    private View buildMemberDeletion(){
        Screen owner=screen;ScrollView page=page();LinearLayout col=column(page);MemberRepository.Session session=membership.current();
        addWithMargin(col,caption(session!=null&&session.review?"這個流程只會處理審查資料，不會刪除正式會員資料或手機上的帳本。取消期限如下方所示。":"申請後有 30 天可取消，以網站顯示的期限為準。若未取消，伺服器會依網站的刪除流程處理。這支手機上的帳本與載具不會因此移除。"),0,8);
        if(memberGate(col,owner,session)){
            addWithMargin(col,action("在網站管理刪除帳號",palette.card,this::openWebDeletion),0,7);
            return page;
        }
        addWithMargin(col,caption("目前帳號："+session.label),0,8);
        if(owner.memberBinding!=session){owner.memberBinding=session;owner.memberLoaded=false;owner.deletion=null;}
        if(!owner.memberLoaded&&!owner.memberBusy)col.post(()->{if(screen==owner&&!owner.memberLoaded)loadMember(owner,session,true);});
        if(owner.memberBusy||!owner.memberLoaded)addWithMargin(col,caption("正在查詢刪除申請…"),0,7);
        else if(owner.deletion!=null){
            MemberRepository.Pending pending=owner.deletion;
            String time=taipeiDate(pending.cancelBy.toEpochMilli(),"yyyy/MM/dd HH:mm")+"（台灣時間）";
            boolean cancellable=pending.canCancel(java.time.Instant.now());
            addWithMargin(col,banner(cancellable?(session.review?"已提出審查資料刪除申請。可在 ":"已向網站提出申請。可在 ")+time+" 前取消。":session.review?"可取消時間已過。實際刪除結果尚未確認。":"可取消時間已過。實際刪除結果尚未確認，請以網站狀態為準。"),0,8);
            if(cancellable)addWithMargin(col,action("取消刪除申請",palette.card,()->new AlertDialog.Builder(this).setTitle("取消這筆刪除申請？")
                .setMessage(session.review?"只會取消目前的審查資料刪除申請。":"會向網站取消 "+session.label+" 的目前申請。")
                .setNegativeButton("返回",null).setPositiveButton("確認取消申請",(d,w)->changeDeletion(owner,session,pending,false)).show()),0,7);
        }else if(owner.expiryObserved){
            addWithMargin(col,banner("查不到目前的刪除申請，這不代表帳號已經刪除。可以重新查詢。"),0,8);
        }else if(owner.memberNotice==null||owner.memberNotice.startsWith("已")||owner.memberNotice.startsWith("需要")){
            addWithMargin(col,action("申請刪除帳號",palette.peach,()->new AlertDialog.Builder(this).setTitle("確認申請刪除帳號？")
                .setMessage(session.review?"只會申請刪除目前的審查資料，與正式會員帳號無關。":"帳號："+session.label+"\n\n這會向網站申請刪除會員帳號及相關會員資料。你可以在網站顯示的期限前取消。")
                .setNegativeButton("返回",null).setPositiveButton("確認送出申請",(d,w)->changeDeletion(owner,session,null,true)).show()),0,7);
        }
        if(owner.memberNotice!=null&&owner.memberNotice.startsWith("需要")){
            TextView verify=action(session.review?"重新驗證審查帳號":"重新驗證 Google 帳號",palette.yellow,()->{
                if(session.review)showReviewerLogin(owner,true);else beginGoogle(owner,true);
            });verify.setEnabled(!owner.memberBusy);addWithMargin(col,verify,0,7);
        }
        if(!owner.memberBusy&&owner.memberLoaded)addWithMargin(col,action("重新查詢",palette.card,()->loadMember(owner,session,true)),0,7);
        if(!session.review)addWithMargin(col,action("在網站管理刪除帳號",palette.card,this::openWebDeletion),0,7);
        return page;
    }
    private void openWebDeletion(){
        try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse("https://savemoneykid.yayalin.com/account#delete-account")));}
        catch(android.content.ActivityNotFoundException unavailable){toast("無法開啟網站");}
    }
    private void loadMember(Screen owner,MemberRepository.Session session,boolean requestStatus){
        if(screen!=owner||owner.memberBusy||membership.current()!=session||LOCK_SESSION.locked(appLock.enabled()))return;
        owner.memberBusy=true;
        boolean expired=owner.deletion!=null&&!owner.deletion.canCancel(java.time.Instant.now());
        // Keep a pending status visible only while its exact signed-in generation is current.
        redrawMember(owner);
        MEMBER_IO.execute(()->{
            MemberRepository.Profile profile=null;MemberRepository.Pending pending=null;String error=null;
            try{if(requestStatus)pending=membership.deletion(session);else profile=membership.profile(session);}catch(Exception e){error=memberProblem(e);}
            MemberRepository.Profile data=profile;MemberRepository.Pending result=pending;String failure=error;
            runOnUiThread(()->{
                if(owner.memberBinding!=session)return;
                owner.memberLoaded=true;owner.memberBusy=false;
                if(failure==null){
                    if(requestStatus){owner.deletion=result;owner.expiryObserved|=expired;}
                    else{owner.memberProfile=data;owner.memberDraft=data.fields;owner.profileConflict=null;owner.clearOccupation=false;}
                }else if(requestStatus){owner.deletion=null;owner.expiryObserved|=expired;}
                // Preserve a successful reauth instruction after the mandatory status refresh.
                if(failure!=null||owner.memberNotice==null||!owner.memberNotice.startsWith("已重新驗證"))owner.memberNotice=failure;
                redrawMember(owner);
            });
        });
    }
    private void saveProfile(Screen owner,MemberRepository.Session session){
        if(screen!=owner||owner.memberBusy||owner.profileConflict!=null||owner.memberProfile==null||membership.current()!=session||LOCK_SESSION.locked(appLock.enabled()))return;
        owner.memberBusy=true;owner.memberNotice=null;MemberRepository.Fields fields=owner.memberDraft;
        long revision=owner.memberProfile.revision;boolean clear=owner.clearOccupation&&fields.occupation==null;
        redrawMember(owner);
        MEMBER_IO.execute(()->{
            MemberRepository.Profile saved=null,conflict=null;String issue=null;
            try{saved=membership.save(session,revision,fields,clear);}catch(MemberRepository.ProfileConflict e){conflict=e.latest;}catch(Exception e){issue=memberProblem(e);}
            MemberRepository.Profile result=saved,latest=conflict;String problem=issue;
            runOnUiThread(()->{
                if(owner.memberBinding!=session)return;
                owner.memberBusy=false;
                if(result!=null){owner.memberProfile=result;owner.memberDraft=result.fields;owner.clearOccupation=false;owner.memberNotice="基本資料已儲存。";}
                else if(latest!=null)owner.profileConflict=latest;
                else owner.memberNotice=problem;
                redrawMember(owner);
            });
        });
    }
    private void changeDeletion(Screen owner,MemberRepository.Session session,MemberRepository.Pending pending,boolean submit){
        if(screen!=owner||owner.memberBusy||owner.expiryObserved||membership.current()!=session||LOCK_SESSION.locked(appLock.enabled()))return;
        if(submit&&owner.deletion!=null||!submit&&(pending==null||owner.deletion!=pending||!pending.canCancel(java.time.Instant.now())))return;
        owner.memberBusy=true;owner.memberNotice=null;redrawMember(owner);
        MEMBER_IO.execute(()->{
            MemberRepository.Pending receipt=null;String problem=null;boolean ok=false,changed=false;
            try{if(submit)receipt=membership.requestDeletion(session);else membership.cancel(session,pending);ok=true;}
            catch(MemberRepository.DeletionChanged mismatch){receipt=mismatch.latest;problem="這筆申請已變更，沒有取消。請確認新的網站狀態。";changed=true;}
            catch(Exception e){problem=session.review&&e instanceof MemberRepository.Failure&&"reauth_required".equals(((MemberRepository.Failure)e).code)?"需要重新驗證審查帳號。驗證不會自動送出申請。":memberProblem(e);}
            MemberRepository.Pending update=receipt;String issue=problem;boolean done=ok,replace=changed;
            runOnUiThread(()->{
                if(owner.memberBinding!=session)return;
                owner.memberBusy=false;owner.memberLoaded=true;
                if(done||replace)owner.deletion=update;
                // An unknown outcome cannot authorize another mutation until a fresh read.
                if(!done&&!replace){owner.deletion=null;}
                owner.memberNotice=done?(submit?"已送出刪除申請。":"已取消刪除申請。") : issue;
                redrawMember(owner);
            });
        });
    }

    private void loadReports(Screen route){
        if(route.reportBusy)return;
        route.reportBusy=true;route.reportNotice=null;
        FEEDBACK_IO.execute(()->{
            FeedbackRepository.State state=null;try{state=feedback.state();}catch(Exception ignored){}
            FeedbackRepository.State result=state;
            runOnUiThread(()->{
                route.reportBusy=false;route.reportLoaded=true;route.feedbackState=result;
                if(result==null)route.reportNotice="目前讀不到這支手機上的回報紀錄。沒有送出任何資料。";
                redrawFeedback(route);
            });
        });
    }
    private void redrawFeedback(Screen route){if(screen==route&&!isFinishing()&&!isDestroyed())renderHere();}
    private View buildFeedback(){
        Screen route=screen;ScrollView scroll=page();LinearLayout body=column(scroll);
        addWithMargin(body,caption("匿名回報。只會送出你確認的描述、分類、App 版本、平台和送出時間。不會附上記帳、發票、載具或帳號資料。"),0,10);
        if(route.reportNotice!=null)addWithMargin(body,banner(route.reportNotice),0,9);
        if(!route.reportLoaded){addWithMargin(body,caption("正在讀取這支手機上的回報紀錄…"),0,8);body.post(()->{if(screen==route&&!route.reportLoaded&&!route.reportBusy)loadReports(route);});return scroll;}
        FeedbackRepository.State state=route.feedbackState;
        if(state==null){addWithMargin(body,action("再讀一次",palette.card,()->loadReports(route)),0,6);return scroll;}
        if(state.pending!=null){
            FeedbackRepository.Draft pending=state.pending;LinearLayout card=hard(palette.card,14);
            addWithMargin(card,heading("這筆回報的結果還沒確認",17),0,5);
            addWithMargin(card,caption("可重試相同內容，不會另建一筆。如放棄重試，先前若已送達，網站仍會保留。"),0,7);
            addWithMargin(card,caption(FeedbackRepository.CATEGORIES[pending.category]+" · "+pending.created.substring(0,Math.min(10,pending.created.length()))),0,6);
            TextView retry=action("重新預覽並重試",palette.yellow,()->confirmFeedback(route,pending));retry.setEnabled(!route.reportBusy);addWithMargin(card,retry,0,6);
            TextView abandon=action("放棄這筆的重試",palette.card,()->new AlertDialog.Builder(this).setTitle("放棄這筆的重試？")
                .setMessage("只會移除這支手機上的待確認內容。不會從網站刪除已送達的回報。")
                .setNegativeButton("取消",null).setPositiveButton("放棄重試",(d,b)->updateFeedbackLocal(route,()->feedback.dropPending(pending))).show());
            abandon.setEnabled(!route.reportBusy);addWithMargin(card,abandon,0,4);addWithMargin(body,card,0,12);
        }else{
            LinearLayout card=hard(palette.card,14);
            addWithMargin(card,heading("哪一類問題？",17),0,5);
            Spinner category=spinner(FeedbackRepository.CATEGORIES,route.reportCategory);category.setContentDescription("問題分類");card.addView(category);
            category.setEnabled(!route.reportBusy);
            category.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener(){
                public void onNothingSelected(android.widget.AdapterView<?> view){}
                public void onItemSelected(android.widget.AdapterView<?> v,View child,int position,long id){route.reportCategory=position;}
            });
            addWithMargin(card,heading("描述一下",17),8,5);
            EditText description=new EditText(this);description.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_FLAG_MULTI_LINE);
            description.setMinLines(5);description.setMaxLines(8);description.setGravity(Gravity.TOP|Gravity.START);
            description.setTextColor(palette.ink);description.setHintTextColor(palette.muted);description.setHint("發生了什麼？至少五個字");
            description.setContentDescription("問題描述");description.setText(route.reportText);description.setSaveEnabled(false);
            description.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);description.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
            description.setFilters(new InputFilter[]{new InputFilter.LengthFilter(4000)});description.setEnabled(!route.reportBusy);
            description.setBackground(shape(palette.cream,palette.border,11));description.setPadding(dp(11),dp(10),dp(11),dp(10));
            addWithMargin(card,description,0,6);
            addWithMargin(card,caption("不要填入密碼、驗證碼、發票或其他敏感資料。送出前會先顯示完整內容。"),0,8);
            TextView preview=action("預覽並送出",palette.yellow,()->{
                try{confirmFeedback(route,FeedbackRepository.Draft.make(description.getText().toString(),BuildConfig.VERSION_NAME,category.getSelectedItemPosition(),java.time.Instant.now()));}
                catch(IllegalArgumentException problem){description.setError("請填 5 到 2,000 個字");}
            });preview.setEnabled(!route.reportBusy);addWithMargin(card,preview,0,5);
            description.addTextChangedListener(new TextWatcher(){
                public void beforeTextChanged(CharSequence text,int start,int count,int after){}
                public void onTextChanged(CharSequence text,int start,int before,int count){route.reportText=text.toString();}
                public void afterTextChanged(Editable edited){}
            });
            addWithMargin(body,card,0,11);
        }
        if(route.reportBusy)addWithMargin(body,caption("處理中…"),0,7);
        addWithMargin(body,heading("我的回報",18),4,7);
        if(state.history.isEmpty())addWithMargin(body,caption("這支手機還沒有已確認送出的回報。"),0,10);
        for(FeedbackRepository.Report report:state.history){
            LinearLayout card=hard(palette.card,13);LinearLayout header=row();weight(header,heading(report.category,15));
            header.addView(caption(report.date.substring(0,Math.min(10,report.date.length()))));card.addView(header);
            TextView excerpt=caption(report.preview);excerpt.setMaxLines(2);excerpt.setEllipsize(android.text.TextUtils.TruncateAt.END);addWithMargin(card,excerpt,5,5);
            if(route.reportReplies.containsKey(report.id)){
                String text=route.reportReplies.get(report.id);
                addWithMargin(card,banner(text.isEmpty()?"還沒有回覆，處理中。":text),0,5);
            }
            LinearLayout controls=row();TextView get=action(route.reportReplies.containsKey(report.id)?"更新回覆":"查看回覆",palette.card,()->loadReply(route,report));
            get.setEnabled(!route.reportBusy);weight(controls,get);hspace(controls,7);
            TextView remove=action("移除本機紀錄",palette.card,()->new AlertDialog.Builder(this).setTitle("移除本機回報紀錄？")
                .setMessage("不會刪除網站上的回報。移除後，這支手機不能再查看這筆回覆。")
                .setNegativeButton("取消",null).setPositiveButton("移除",(d,b)->updateFeedbackLocal(route,()->feedback.removeLocal(report))).show());
            remove.setEnabled(!route.reportBusy);weight(controls,remove);addWithMargin(card,controls,0,5);
            addWithMargin(body,card,0,9);
        }
        return scroll;
    }
    private void confirmFeedback(Screen route,FeedbackRepository.Draft draft){
        if(route.reportBusy||screen!=route)return;
        hideKeyboard();
        String date=draft.created;
        try{date=taipeiDate(java.time.Instant.parse(draft.created).toEpochMilli(),"yyyy/MM/dd HH:mm:ss")+"（台灣時間）";}catch(java.time.DateTimeException ignored){}
        String contents="送往：省錢屁孩網站（savemoneykid.yayalin.com）\n"
            +"分類："+FeedbackRepository.CATEGORIES[draft.category]+"\n"
            +"版本："+draft.version+" · Android\n"
            +"記錄時間："+date+"\n\n"+draft.content;
        AlertDialog confirmation=new AlertDialog.Builder(this).setTitle("確認匿名送出回報").setMessage(contents).setNegativeButton("返回",null)
            .setPositiveButton("送出回報",(dialog,id)->sendFeedback(route,draft)).create();
        confirmation.show();
        if(appLock.enabled()&&confirmation.getWindow()!=null)confirmation.getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
    }
    private void sendFeedback(Screen route,FeedbackRepository.Draft draft){
        if(route.reportBusy||screen!=route||LOCK_SESSION.locked(appLock.enabled()))return;
        route.reportBusy=true;route.reportNotice=null;redrawFeedback(route);
        FEEDBACK_IO.execute(()->{
            FeedbackRepository.State state=null;boolean sent=false;String problem=null;
            try{state=feedback.send(draft);sent=true;}catch(Exception fail){
                int status=fail instanceof FeedbackRepository.Failure?((FeedbackRepository.Failure)fail).status:0;
                if(status==404||status==501||status==503)problem="網站目前無法接收回報，這筆尚未確認送達。";
                else if(status==429)problem="網站暫時限制回報次數，請稍後再試。";
                else if(status==507)problem="本機回報紀錄已滿。可移除不再需要的本機紀錄後再試。";
                else problem="沒有拿到送出的確認。重試會沿用同一筆回報。";
                try{state=feedback.state();}catch(Exception ignored){}
            }
            FeedbackRepository.State latest=state;boolean verified=sent;String message=problem;
            runOnUiThread(()->{
                route.reportBusy=false;route.feedbackState=latest;
                route.reportNotice=verified?"回報已送出。可在下方查看回覆。":message;
                if(verified)route.reportText="";
                redrawFeedback(route);
            });
        });
    }
    private interface LocalFeedbackChange{FeedbackRepository.State run()throws Exception;}
    private void updateFeedbackLocal(Screen route,LocalFeedbackChange change){
        if(route.reportBusy||screen!=route||LOCK_SESSION.locked(appLock.enabled()))return;
        route.reportBusy=true;redrawFeedback(route);
        FEEDBACK_IO.execute(()->{
            FeedbackRepository.State result=null;try{result=change.run();}catch(Exception ignored){}
            FeedbackRepository.State state=result;
            runOnUiThread(()->{route.reportBusy=false;if(state!=null){route.feedbackState=state;route.reportNotice=null;}
                else route.reportNotice="沒有儲存這個變更，原本的回報記錄仍保留。";redrawFeedback(route);});
        });
    }
    private void loadReply(Screen route,FeedbackRepository.Report report){
        if(route.reportBusy||screen!=route||LOCK_SESSION.locked(appLock.enabled()))return;
        route.reportBusy=true;redrawFeedback(route);
        FEEDBACK_IO.execute(()->{
            String reply=null;try{reply=feedback.reply(report);}catch(Exception ignored){}
            String text=reply;
            runOnUiThread(()->{
                route.reportBusy=false;if(text==null)route.reportNotice="目前讀不到這筆回覆，請稍後再試。";
                else{route.reportReplies.put(report.id,text);route.reportNotice=null;}
                redrawFeedback(route);
            });
        });
    }

    // ---------- 條碼卡（套用主題與背景圖；條碼區固定白底黑條） ----------

    private void buildCarrierCard(LinearLayout col, Theme theme) {
        LinearLayout card = card(16);
        card.setBackground(themedCardBg(theme));

        card.addView(label("手機條碼載具", 16, theme.cardInk, Typeface.BOLD));
        addWithMargin(card, label("結帳時出示給店員掃描，雲端發票直接存進你的載具。條碼只存在這支手機，不會上傳。", 12, theme.cardMuted, Typeface.NORMAL), 4, 10);

        final String saved = prefs().getString("carrier", null);
        if (saved != null) {
            // 條碼區固定白底黑條、保留靜區，不隨主題或背景圖改變，確保店員掃得到。
            Code128View barcode = new Code128View(this);
            barcode.setCode(saved);
            LinearLayout box = new LinearLayout(this);
            box.setOrientation(LinearLayout.VERTICAL);
            GradientDrawable wb = new GradientDrawable();
            wb.setColor(0xFFFFFFFF);
            wb.setCornerRadius(dp(10));
            wb.setStroke(dp(1), palette.border);
            box.setBackground(wb);
            box.setPadding(dp(12), dp(12), dp(12), dp(12));
            box.addView(barcode, new LinearLayout.LayoutParams(-1, dp(90)));
            TextView codeText = label(saved, 18, palette.ink, Typeface.BOLD);
            codeText.setGravity(Gravity.CENTER);
            codeText.setLetterSpacing(0.10f);
            addWithMargin(box, codeText, 6, 0);
            card.addView(box);
        } else {
            TextView empty = label("還沒有存條碼。在下方輸入你的財政部手機條碼（斜線 + 7 碼）。", 13, theme.cardMuted, Typeface.NORMAL);
            addWithMargin(card, empty, 2, 10);
        }

        LinearLayout inputRow = new LinearLayout(this);
        inputRow.setOrientation(LinearLayout.HORIZONTAL);
        inputRow.setGravity(Gravity.CENTER_VERTICAL);
        final EditText input = new EditText(this);
        input.setHint(saved == null ? "輸入手機條碼，例如 /ABC1234" : "輸入新條碼可更換");
        input.setTextSize(15);
        input.setTextColor(theme.cardInk);
        input.setHintTextColor(theme.cardMuted);
        input.setSingleLine(true);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        input.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        input.setBackground(null);
        inputRow.addView(input, new LinearLayout.LayoutParams(0, -2, 1f));
        TextView saveBtn = label("儲存", 14, 0xFFFFFFFF, Typeface.BOLD);
        GradientDrawable sbg = new GradientDrawable();
        sbg.setColor(palette.accent);
        sbg.setCornerRadius(dp(10));
        saveBtn.setBackground(sbg);
        saveBtn.setGravity(Gravity.CENTER);
        saveBtn.setPadding(dp(16), dp(10), dp(16), dp(10));
        saveBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                String norm = normalizeCarrier(input.getText().toString());
                if (norm == null) {
                    Toast.makeText(MainActivity.this, "格式不對：斜線後須有 7 碼，可用英數及 . + -", Toast.LENGTH_LONG).show();
                    return;
                }
                prefs().edit().putString("carrier", norm).apply();
                CarrierWidget.refresh(MainActivity.this);
                Toast.makeText(MainActivity.this, "已存好，只存在這支手機", Toast.LENGTH_SHORT).show();
                showTab(3);
            }
        });
        inputRow.addView(saveBtn);
        addWithMargin(card, inputRow, 10, 0);

        if (saved != null) {
            TextView del = label("刪除已存的條碼", 12, theme.cardMuted, Typeface.NORMAL);
            del.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    new AlertDialog.Builder(MainActivity.this).setTitle("刪除已存的條碼？").setNegativeButton("取消",null)
                        .setPositiveButton("刪除",(d,w)->{prefs().edit().remove("carrier").apply();CarrierWidget.refresh(MainActivity.this);showTab(3);}).show();
                }
            });
            addWithMargin(card, del, 8, 0);
        }

        TextView apply = label("還沒有手機條碼？請向財政部電子發票整合服務平台申請。", 12, palette.accent, Typeface.BOLD);
        addWithMargin(card, apply, 10, 0);
        addWithMargin(col, card, 0, 12);
    }

    // ---------- 卡片樣式（內建主題 + 本機圖片背景） ----------

    private void buildStyleCard(LinearLayout col, Theme current) {
        LinearLayout card = card(16);
        card.addView(label("卡片樣式", 16, palette.ink, Typeface.BOLD));
        addWithMargin(card, label("換個心情。不管選哪種樣式，掃描用的條碼區永遠是白底黑條，方便店員掃描；尚未在門市實測。", 12, palette.muted, Typeface.NORMAL), 4, 10);

        // 內建主題橫向選擇列
        HorizontalScrollView hsv = new HorizontalScrollView(this);
        hsv.setHorizontalScrollBarEnabled(false);
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        hsv.addView(row);
        for (final Theme t : Theme.builtins()) {
            row.addView(themeChip(t, current));
        }
        String customName = prefs().getString("custom_name", null);
        if (Theme.ID_CUSTOM.equals(prefs().getString("theme_id", "cream")) && customName != null) {
            row.addView(themeChip(Theme.current(prefs()), current));
        }
        addWithMargin(card, hsv, 0, 10);

        // 本機圖片背景（系統選擇器，不需要儲存空間權限）
        LinearLayout imgRow = new LinearLayout(this);
        imgRow.setOrientation(LinearLayout.HORIZONTAL);
        imgRow.setGravity(Gravity.CENTER_VERTICAL);
        TextView pick = pill("選擇裝置上的圖片", palette.accent, 0xFFFFFFFF);
        pick.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("image/*");
                try {
                    startActivityForResult(intent, REQ_PICK_IMAGE);
                } catch (Exception e) {
                    Toast.makeText(MainActivity.this, "找不到可以選圖片的 App", Toast.LENGTH_SHORT).show();
                }
            }
        });
        imgRow.addView(pick);
        if (bgFile().exists()) {
            TextView clear = label("移除背景圖片", 12, palette.muted, Typeface.NORMAL);
            clear.setPadding(dp(14), 0, 0, 0);
            clear.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    bgFile().delete();
                    showTab(3);
                }
            });
            imgRow.addView(clear);
        }
        card.addView(imgRow);

        if (bgFile().exists()) {
            // 預覽縮圖：匯入的圖片先在這裡確認，條碼區不受影響。
            ImageView preview = new ImageView(this);
            Bitmap bmp = BitmapFactory.decodeFile(bgFile().getAbsolutePath());
            if (bmp != null) {
                preview.setImageBitmap(bmp);
                preview.setScaleType(ImageView.ScaleType.CENTER_CROP);
                addWithMargin(card, preview, 10, 0);
                preview.setLayoutParams(new LinearLayout.LayoutParams(-1, dp(120)));
            }
        }
        addWithMargin(card, label("支援 JPEG、PNG、WebP 等系統可解碼的常見圖片格式；圖片會縮小後存在手機本機，不會上傳。", 11, palette.muted, Typeface.NORMAL), 8, 0);
        addWithMargin(col, card, 0, 12);
    }

    private View themeChip(final Theme t, Theme current) {
        LinearLayout chip = new LinearLayout(this);
        chip.setOrientation(LinearLayout.VERTICAL);
        chip.setGravity(Gravity.CENTER);
        GradientDrawable g = new GradientDrawable();
        g.setColor(t.cardBg);
        g.setCornerRadius(dp(12));
        g.setStroke(dp(t.id.equals(current.id) ? 2 : 1), t.id.equals(current.id) ? palette.accent : palette.border);
        chip.setBackground(g);
        chip.setPadding(dp(14), dp(10), dp(14), dp(10));
        chip.addView(label("Aa", 14, t.cardInk, Typeface.BOLD));
        chip.addView(label(t.name, 11, t.cardMuted, Typeface.NORMAL));
        chip.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Theme.select(prefs(), t);
                showTab(3);
            }
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2);
        lp.rightMargin = dp(8);
        chip.setLayoutParams(lp);
        return chip;
    }

    /** 卡片背景：有匯入圖片時用圖片，否則用主題色。 */
    private Drawable themedCardBg(Theme theme) {
        if (bgFile().exists()) {
            Bitmap bmp = BitmapFactory.decodeFile(bgFile().getAbsolutePath());
            if (bmp != null) {
                BitmapDrawable d = new BitmapDrawable(getResources(), bmp);
                d.setGravity(Gravity.CENTER);
                return d;
            }
        }
        GradientDrawable g = new GradientDrawable();
        g.setColor(theme.cardBg);
        g.setCornerRadius(dp(16));
        g.setStroke(dp(1), palette.border);
        return g;
    }

    // ---------- 主題檔分享（只含顏色，不含條碼與圖片） ----------

    private void buildShareCard(LinearLayout col) {
        LinearLayout card = card(16);
        card.addView(label("分享主題", 16, palette.ink, Typeface.BOLD));
        addWithMargin(card, label("主題檔是一段純文字（JSON），只記錄卡片的顏色設定，格式說明寫在 THEMES.md。不包含、也讀不到你的載具條碼、背景圖片或任何其他資料。", 12, palette.muted, Typeface.NORMAL), 4, 10);

        LinearLayout row1 = new LinearLayout(this);
        row1.setOrientation(LinearLayout.HORIZONTAL);
        TextView share = pill("分享主題", palette.accent, 0xFFFFFFFF);
        share.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                String json = Theme.exportJson(Theme.current(prefs()));
                Intent send = new Intent(Intent.ACTION_SEND);
                send.setType("text/plain");
                send.putExtra(Intent.EXTRA_TEXT, json);
                try {
                    startActivity(Intent.createChooser(send, "分享主題檔"));
                } catch (Exception e) {
                    Toast.makeText(MainActivity.this, "找不到可以分享的 App", Toast.LENGTH_SHORT).show();
                }
            }
        });
        row1.addView(share);

        TextView save = pill("存成主題檔", palette.card, palette.accent);
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(-2, -2);
        slp.leftMargin = dp(10);
        save.setLayoutParams(slp);
        save.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("application/json");
                intent.putExtra(Intent.EXTRA_TITLE, "carrier-theme.json");
                try {
                    startActivityForResult(intent, REQ_EXPORT_THEME);
                } catch (Exception e) {
                    Toast.makeText(MainActivity.this, "找不到可以存檔的 App", Toast.LENGTH_SHORT).show();
                }
            }
        });
        row1.addView(save);
        card.addView(row1);

        LinearLayout row2 = new LinearLayout(this);
        row2.setOrientation(LinearLayout.HORIZONTAL);
        TextView openFile = pill("從檔案匯入", palette.card, palette.accent);
        openFile.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("*/*");
                try {
                    startActivityForResult(intent, REQ_IMPORT_THEME);
                } catch (Exception e) {
                    Toast.makeText(MainActivity.this, "找不到可以選檔案的 App", Toast.LENGTH_SHORT).show();
                }
            }
        });
        row2.addView(openFile);

        TextView paste = pill("貼上文字匯入", palette.card, palette.accent);
        LinearLayout.LayoutParams plp = new LinearLayout.LayoutParams(-2, -2);
        plp.leftMargin = dp(10);
        paste.setLayoutParams(plp);
        paste.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                showImportDialog();
            }
        });
        row2.addView(paste);
        addWithMargin(card, row2, 10, 0);
        addWithMargin(col, card, 0, 12);
    }

    /** 套用匯入的主題；回傳錯誤訊息，成功回傳 null。 */
    String applyImportedTheme(String raw) {
        Theme t = Theme.importJson(raw);
        if (t == null) return "這不是有效的主題檔";
        Theme.saveCustom(prefs(), t);
        return null;
    }

    private void showImportDialog() {
        final EditText input = new EditText(this);
        input.setHint("把朋友分享的主題檔文字貼在這裡");
        input.setMinLines(3);
        input.setTextSize(13);
        input.setTextColor(palette.ink);
        new AlertDialog.Builder(this)
                .setTitle("匯入主題檔")
                .setView(input)
                .setPositiveButton("匯入", (d, w) -> {
                    String err = applyImportedTheme(input.getText().toString());
                    if (err != null) {
                        Toast.makeText(this, err, Toast.LENGTH_LONG).show();
                        return;
                    }
                    Toast.makeText(this, "已套用主題", Toast.LENGTH_SHORT).show();
                    showTab(3);
                })
                .setNegativeButton("取消", null)
                .show();
    }

    // ---------- 圖片與主題檔匯入（本機、離線、有大小上限） ----------

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if(requestCode==DEVICE_AUTH){
            Runnable verified=deviceAuthorization;Screen owner=deviceAuthorizationOwner;deviceAuthorization=null;deviceAuthorizationOwner=null;
            if(resultCode==RESULT_OK&&owner==screen&&verified!=null&&!isFinishing()&&!isDestroyed()){LOCK_SESSION.allow();verified.run();}
            return;
        }
        if (resultCode != RESULT_OK || data == null) return;
        Uri uri = data.getData();
        if (uri == null) return;
        if(requestCode==REQ_RECEIPT_PHOTO){if(RECEIPT.equals(screen.kind))scanReceipt(uri);return;}
        if(requestCode==REQ_WIDGET_PHOTO){
            android.content.Context app=getApplicationContext();
            WIDGET_IMAGE_QUEUE.execute(()->{
                String err=importBoundedImage(app,uri,CarrierWidget.photoFile(app));
                if(err==null){app.getSharedPreferences("tools",MODE_PRIVATE).edit().putString(CarrierWidget.STYLE,CarrierWidget.Skin.PHOTO.id).apply();CarrierWidget.refresh(app);}
                runOnUiThread(()->{if(isDestroyed()||isFinishing())return;if(err==null){toast("已套用照片底圖，只存在手機");if(TOOLS.equals(screen.kind))renderHere();}else toast(err);});
            });
            return;
        }
        if (requestCode == REQ_PICK_IMAGE) {
            String err = importImage(uri);
            Toast.makeText(this, err != null ? err : "背景圖片已設定", Toast.LENGTH_LONG).show();
            showTab(3);
        } else if (requestCode == REQ_EXPORT_THEME) {
            String err = writeThemeTo(uri);
            Toast.makeText(this, err != null ? err : "主題檔已存好", Toast.LENGTH_LONG).show();
        } else if (requestCode == REQ_IMPORT_THEME) {
            String err = readThemeFrom(uri);
            if (err != null) {
                Toast.makeText(this, err, Toast.LENGTH_LONG).show();
            } else {
                Toast.makeText(this, "已套用主題", Toast.LENGTH_SHORT).show();
            }
            showTab(3);
        }
    }

    /** 把目前主題寫進使用者選的檔案；回傳錯誤訊息，成功回傳 null。 */
    String writeThemeTo(Uri uri) {
        try {
            OutputStream out = getContentResolver().openOutputStream(uri);
            if (out == null) return "寫入檔案失敗";
            out.write(Theme.exportJson(Theme.current(prefs())).getBytes("UTF-8"));
            out.close();
            return null;
        } catch (Exception e) {
            return "寫入檔案失敗";
        }
    }

    /** 從使用者選的檔案讀入主題；有大小上限。回傳錯誤訊息，成功回傳 null。 */
    String readThemeFrom(Uri uri) {
        String raw;
        try {
            InputStream in = getContentResolver().openInputStream(uri);
            if (in == null) return "讀不到這個檔案";
            java.io.ByteArrayOutputStream buf = new java.io.ByteArrayOutputStream();
            byte[] tmp = new byte[4096];
            int total = 0;
            int n;
            while ((n = in.read(tmp)) != -1) {
                total += n;
                if (total > MAX_THEME_BYTES) {
                    in.close();
                    return "主題檔太大，不是有效的檔案";
                }
                buf.write(tmp, 0, n);
            }
            in.close();
            raw = new String(buf.toByteArray(), "UTF-8");
        } catch (Exception e) {
            return "讀取檔案時出錯";
        }
        return applyImportedTheme(raw);
    }

    private View widgetSkinPicker(CarrierWidget.Skin preset){
        boolean current=preset==CarrierWidget.skin(this);
        LinearLayout line=row();line.setMinimumHeight(dp(66));line.setBackground(ripple(current?palette.peach:palette.card,current?palette.accent:palette.border,13));line.setPadding(dp(8),dp(6),dp(11),dp(6));
        FrameLayout sample=new FrameLayout(this);sample.setBackground(shape(palette.cream,0,9));sample.setClipToOutline(true);
        ImageView art=new ImageView(this);art.setScaleType(ImageView.ScaleType.CENTER_CROP);
        Bitmap photo=preset==CarrierWidget.Skin.PHOTO?CarrierWidget.selectedPhoto(this):null;
        if(photo!=null)art.setImageBitmap(photo);else art.setImageResource(preset.art);
        art.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        sample.addView(art,new FrameLayout.LayoutParams(-1,-1));
        ImageView fake=icon(R.drawable.smk_barcode,palette.ink);fake.setBackground(shape(0xFFFFFFFF,0,4));fake.setPadding(dp(3),dp(1),dp(3),dp(1));
        FrameLayout.LayoutParams tile=new FrameLayout.LayoutParams(dp(57),dp(17),Gravity.BOTTOM|Gravity.CENTER_HORIZONTAL);tile.bottomMargin=dp(5);sample.addView(fake,tile);
        line.addView(sample,new LinearLayout.LayoutParams(dp(72),dp(47)));hspace(line,12);
        LinearLayout wording=vertical();wording.addView(heading(preset.title,14));
        String desc=preset==CarrierWidget.Skin.PHOTO?(photo!=null?"自己的照片":"內建風景插畫，也能換照片"):preset==CarrierWidget.Skin.BRAND?"招牌黃底、手繪細線":"深棕底、暖色光帶";
        wording.addView(caption(desc));weight(line,wording);
        if(current)line.addView(label("使用中",12,palette.accent,Typeface.BOLD));
        line.setContentDescription(preset.title+"，"+desc+(current?"，使用中":""));line.setSelected(current);
        line.setOnClickListener(v->{prefs().edit().putString(CarrierWidget.STYLE,preset.id).apply();CarrierWidget.refresh(this);renderHere();});
        return line;
    }
    private void pickWidgetPhoto(){
        Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
        try{startActivityForResult(i,REQ_WIDGET_PHOTO);}catch(Exception ex){toast("找不到可以選照片的 App");}
    }
    /** 把選到的圖片縮小存進內部儲存空間；回傳錯誤訊息，成功回傳 null。 */
    String importImage(Uri uri){return importBoundedImage(this,uri,bgFile());}
    static String importBoundedImage(android.content.Context context,Uri uri, File dest){
        File tmp=null;
        try{
            tmp=File.createTempFile("picked_image_",".tmp",context.getCacheDir());
            try(InputStream in=context.getContentResolver().openInputStream(uri);OutputStream out=new FileOutputStream(tmp)){
                if(in==null)return "讀不到這張圖片";
                byte[] buf=new byte[8192];int total=0,n;
                while((n=in.read(buf))!=-1){total+=n;if(total>MAX_IMAGE_BYTES)return "圖片太大（超過 24 MB），換一張試試";out.write(buf,0,n);}
            }
            return shrinkInto(tmp,dest);
        }catch(Exception e){return "讀取圖片時出錯";}
        finally{if(tmp!=null)tmp.delete();}
    }

    /** 解碼並縮小圖片；可單獨測試。成功回傳 null。 */
    static String shrinkInto(File src, File dst) {
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeFile(src.getAbsolutePath(), bounds);
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            return "這個檔案不是支援的圖片格式";
        }
        if (bounds.outWidth > MAX_SOURCE_DIM || bounds.outHeight > MAX_SOURCE_DIM) {
            return "圖片尺寸太大，換一張試試";
        }
        int sample = 1;
        int longest = Math.max(bounds.outWidth, bounds.outHeight);
        while (longest / (sample * 2) >= TARGET_DIM) {
            sample *= 2;
        }
        BitmapFactory.Options opts = new BitmapFactory.Options();
        opts.inSampleSize = sample;
        Bitmap bmp = BitmapFactory.decodeFile(src.getAbsolutePath(), opts);
        if (bmp == null) {
            return "圖片解碼失敗";
        }
        int w = bmp.getWidth();
        int h = bmp.getHeight();
        int longEdge = Math.max(w, h);
        if (longEdge > TARGET_DIM) {
            float scale = (float) TARGET_DIM / longEdge;
            Bitmap scaled = Bitmap.createScaledBitmap(bmp, Math.max(1, Math.round(w * scale)),
                    Math.max(1, Math.round(h * scale)), true);
            bmp.recycle();
            bmp = scaled;
        }
        android.util.AtomicFile output=new android.util.AtomicFile(dst);
        FileOutputStream out=null;
        try {
            out=output.startWrite();
            if(!bmp.compress(Bitmap.CompressFormat.JPEG,85,out))throw new java.io.IOException();
            output.finishWrite(out);out=null;
        }catch(Exception e){
            if(out!=null)output.failWrite(out);
            return "存圖片時出錯";
        }finally{bmp.recycle();}
        return null;
    }

    private TextView pill(String s, int bg, int fg) {
        TextView t = label(s, 13, fg, Typeface.BOLD);
        GradientDrawable g = new GradientDrawable();
        g.setColor(bg);
        g.setCornerRadius(dp(10));
        g.setStroke(dp(1), bg == palette.card ? palette.accent : bg);
        t.setBackground(g);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(14), dp(9), dp(14), dp(9));
        return t;
    }

    private String topCat(Map<String, Double> byCat) {

        String best = "";
        double max = -1;
        for (Map.Entry<String, Double> e : byCat.entrySet()) {
            if (e.getValue() > max) {
                max = e.getValue();
                best = e.getKey();
            }
        }
        return best;
    }
    private SharedPreferences appPrefs(){return getSharedPreferences("preview_local",MODE_PRIVATE);}
    private String goal(){return appPrefs().getString("goal","");}
    private void restoreLocal(){
        try { JSONObject o=new JSONObject(appPrefs().getString("cart","{}"));
            java.util.Iterator<String> keys=o.keys();while(keys.hasNext()){String k=keys.next();int n=o.optInt(k);if(n>0&&n<=99&&(k.matches("cp[0-9]+")||Sync.isTest()&&Catalog.byId(k)!=null))cart.put(k,n);}
        }catch(Exception ignored){}
        try{JSONArray arr=new JSONArray(appPrefs().getString("recent","[]"));for(int i=0;i<Math.min(arr.length(),8);i++)recentSearch.add(arr.getString(i));}catch(Exception ignored){}
    }
    private void setCart(Catalog.Product p,int count){
        if(count<=0)cart.remove(p.id);else {cart.put(p.id,Math.min(99,count));priceWatches.rememberPrice(p);}
        appPrefs().edit().putString("cart",new JSONObject(cart).toString()).apply();refreshCartBadge();
    }
    private void remember(String term){
        String q=term.trim();if(q.isEmpty())return;
        recentSearch.removeIf(old->old.equalsIgnoreCase(q));recentSearch.add(0,q);
        while(recentSearch.size()>8)recentSearch.remove(recentSearch.size()-1);
        appPrefs().edit().putString("recent",new JSONArray(recentSearch).toString()).apply();
    }
    private void toast(String s){Toast.makeText(this,s,Toast.LENGTH_SHORT).show();}
    private LinearLayout row(){LinearLayout v=new LinearLayout(this);v.setOrientation(LinearLayout.HORIZONTAL);v.setGravity(Gravity.CENTER_VERTICAL);return v;}
    private LinearLayout vertical(){LinearLayout v=new LinearLayout(this);v.setOrientation(LinearLayout.VERTICAL);return v;}
    private void weight(LinearLayout v,View child){v.addView(child,new LinearLayout.LayoutParams(0,-2,1f));}
    private void hspace(LinearLayout p,int width){p.addView(new View(this),new LinearLayout.LayoutParams(dp(width),1));}
    private GradientDrawable shape(int fill,int edge,float radius){GradientDrawable g=new GradientDrawable();g.setColor(fill);g.setCornerRadius(dp(radius));if(edge!=0)g.setStroke(dp(1.5f),edge);return g;}
    private Drawable ripple(int fill,int edge,float r){return new RippleDrawable(ColorStateList.valueOf(0x22463A32),shape(fill,edge,r),null);}
    private Drawable hardBg(int fill,int r){
        LayerDrawable d=new LayerDrawable(new Drawable[]{shape(palette.shadow,0,r),shape(fill,palette.ink,r)});
        d.setLayerInset(0,dp(3),dp(4),0,0);d.setLayerInset(1,0,0,dp(3),dp(4));return d;
    }
    private LinearLayout hard(int fill,int pad){LinearLayout v=vertical();v.setBackground(hardBg(fill,16));v.setPadding(dp(pad),dp(pad),dp(pad+3),dp(pad+4));return v;}
    private TextView action(String text,int fill,Runnable call){
        TextView t=label(text,14,palette.textOn(fill),Typeface.BOLD);t.setGravity(Gravity.CENTER);
        t.setMinHeight(dp(48));t.setPadding(dp(10),dp(8),dp(10),dp(8));t.setBackground(ripple(fill,palette.ink,13));
        if(call!=null)t.setOnClickListener(v->call.run());return t;
    }
    private ImageView icon(int res,int color){ImageView i=new ImageView(this);i.setImageResource(res);i.setColorFilter(color);i.setScaleType(ImageView.ScaleType.FIT_CENTER);i.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);return i;}
    private ScrollView page(){ScrollView s=new ScrollView(this);s.setFillViewport(false);s.setClipToPadding(false);s.setVerticalScrollBarEnabled(false);return s;}
    private LinearLayout column(ScrollView s){LinearLayout p=vertical();p.setPadding(dp(16),dp(10),dp(16),dp(22));s.addView(p,new ScrollView.LayoutParams(-1,-2));return p;}
    private TextView heading(String s,int size){return label(s,size,palette.ink,Typeface.BOLD);}
    private TextView caption(String s){return label(s,13,palette.muted,Typeface.NORMAL);}
    private TextView banner(String s){TextView t=label(s,13,palette.ink,Typeface.NORMAL);t.setBackground(shape(palette.peach,0,12));t.setPadding(dp(13),dp(9),dp(13),dp(9));return t;}
    private void divider(LinearLayout p){ View line=new View(this);line.setBackgroundColor(palette.border);LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,dp(1));lp.topMargin=dp(10);lp.bottomMargin=dp(7);p.addView(line,lp); }
    private void section(LinearLayout p,String text,String button,int fill,Runnable onClick){LinearLayout r=row();weight(r,heading(text,21));if(onClick!=null)r.addView(action(button,fill,onClick));addWithMargin(p,r,5,8);}
    private void beginEntry(Expense e,boolean edit){editingDraft=e;Screen next=new Screen(ADD);next.expenseId=edit&&e!=null?e.id:0;open(next);}
    private void expenseActions(Expense e){new AlertDialog.Builder(this).setTitle(e.cat+" · "+money(e.amount)).setItems(new String[]{"編輯這筆","刪除這筆"},(d,w)->{
        if(w==0) beginEntry(e,true);else new AlertDialog.Builder(this).setTitle("刪除這筆紀錄？")
            .setMessage(e.date+" · "+e.cat+" · "+money(e.amount)).setNegativeButton("取消",null)
            .setPositiveButton("刪除",(a,b)->{if(store.remove(e.id)){toast("已刪除");renderHere();}else toast("沒有刪除成功，請再試一次");}).show();
    }).setNegativeButton("取消",null).show();}
    private void renderHere(){if(renderedScroll!=null)screen.scroll=renderedScroll.getScrollY();render();}
    private void monthNow(){open(new Screen(MONTH));}
    private View buildHome(){
        ScrollView s=page();LinearLayout p=column(s);
        addWithMargin(p,heading("省錢屁孩",29),0,3);
        addWithMargin(p,caption("開 App 就能記一筆，再順手找好康。"),0,13);
        LinearLayout m=hard(palette.card,15);LinearLayout title=row();weight(title,heading("本月支出",17));TextView badge=caption("本機帳本");badge.setBackground(shape(palette.cream,palette.border,14));badge.setPadding(dp(8),dp(4),dp(8),dp(4));title.addView(badge);m.addView(title);
        String prefix=new SimpleDateFormat("yyyy-MM", Locale.US).format(Calendar.getInstance().getTime());
        List<Expense> thisMonth=store.forMonth(prefix);
        addWithMargin(m,label(money(ExpenseStore.total(thisMonth)),35,palette.accent,Typeface.BOLD),1,8);
        if(budget()>0){double used=0;for(Expense e:thisMonth)if("購物".equals(e.cat))used+=e.amount;
            addWithMargin(m,caption("購物預算 "+money(budget())+" · 已記 "+money(used)),0,7);
        }
        LinearLayout buttons=row();weight(buttons,action("＋ 記一筆",palette.yellow,()->beginEntry(null,false)));hspace(buttons,8);weight(buttons,action("看月總覽",palette.card,this::monthNow));m.addView(buttons);
        divider(m);List<Expense> list=store.all();LinearLayout repeat=row();LinearLayout caption=vertical();caption.addView(heading("快速重記",15));caption.addView(caption(list.isEmpty()?"先存下一筆支出，就能快速重記。":"帶入上一筆的金額、分類，可改再存。"));weight(repeat,caption);
        if(!list.isEmpty()){Expense e=list.get(0);TextView re=action(e.cat+" "+money(e.amount),palette.cream,()->beginEntry(e,false));repeat.addView(re);}m.addView(repeat);
        addWithMargin(p,m,0,13);
        String g=goal();boolean deals="deals".equals(g);LinearLayout pref=hard(palette.peach,15);LinearLayout preft=row();
        weight(preft,heading(g.isEmpty()?"你的逛法：未設定":deals?"你的逛法：想挖好康":"你的逛法：想省錢",16));preft.addView(action("調整",palette.card,()->open(newPreferences())));pref.addView(preft);
        pref.addView(caption(live()?(deals?"新上架與近期低價排在前面。可到偏好改排序。":"先看低於近 30 天高點的商品。可到偏好改排序。"):(deals?"同步後會把新收錄與近期低價排在前面。":"同步後先看低於近 30 天高點的商品。可到偏好改排序。")));addWithMargin(p,pref,0,12);
        addWithMargin(p,banner(live()?"價格由酷澎每小時同步，實際以酷澎結帳頁為準。":"尚未取得商品資料，連網後會同步。"),0,9);
        section(p,deals?"新上架":"省錢選品","逛全部",palette.card,()->showTab(1));
        homeProducts(p,RecommendationPolicy.home(visibleProducts(),deals,preferredTags()),2);
        List<Catalog.Product> drops=RecommendationPolicy.homeDrops(visibleProducts());
        if(!drops.isEmpty()){
            addWithMargin(p,heading("降價排行",18),8,3);
            addWithMargin(p,caption(live()?"較近 30 天高點降最多":"範例資料，不代表實際價格。"),0,8);
            homeProducts(p,drops,3);
        }
        SiteEvents eventStore=offers();
        if(!eventStore.failed())refreshOffers(false);
        java.time.LocalDate today=java.time.LocalDate.now(SiteEvents.TAIPEI);int upcoming=0;
        for(SiteEvents.Offer offer:visibleOffers(eventStore)){
            if(offer.date!=null&&offer.date.isBefore(today))continue;
            if(upcoming==0)addWithMargin(p,heading("近期檔期",18),8,7);
            offerRow(p,offer);if(++upcoming==3)break;
        }
        if(upcoming>0)addWithMargin(p,action("看好康日曆",palette.card,()->{Screen next=new Screen(TOPIC);next.cat=Catalog.CALENDAR_TOPIC;open(next);}),1,14);
        return s;
    }
    private void homeProducts(LinearLayout p,List<Catalog.Product> products,int max){
        int n=0;
        for(Catalog.Product product:products){
            LinearLayout v=hard(palette.card,10);LinearLayout r=row();r.addView(illustration(product,40),new LinearLayout.LayoutParams(dp(55),dp(57)));hspace(r,10);LinearLayout l=vertical();l.addView(heading(product.name,15));l.addView(label(money(product.price)+" "+priceWord(),15,palette.accent,Typeface.BOLD));weight(r,l);v.addView(r);v.setOnClickListener(x->openProduct(product));addWithMargin(p,v,0,8);if(++n==max)break;
        }
    }
    private View buildLedger(){
        ScrollView s=page();LinearLayout p=column(s);
        LinearLayout headline=row();LinearLayout words=vertical();words.addView(heading("我的記帳",26));words.addView(caption("本機帳本，不用登入。"));weight(headline,words);
        headline.addView(new PiggyScene(this,store.all().isEmpty()?PiggyScene.Pose.SEATED:PiggyScene.Pose.RUNNING,true),new LinearLayout.LayoutParams(dp(78),dp(57)));
        addWithMargin(p,headline,0,9);
        LinearLayout b=row();weight(b,action("＋ 記一筆",palette.yellow,()->beginEntry(null,false)));hspace(b,8);weight(b,action("看月總覽",palette.card,this::monthNow));addWithMargin(p,b,0,16);
        addWithMargin(p,action("掃描紙本發票",palette.card,()->open(new Screen(RECEIPT))),0,14);
        addWithMargin(p,quickLedger(),0,13);
        addWithMargin(p,action("查看每週回顧",palette.card,()->openReview(LedgerStats.Period.WEEK,0)),0,11);
        section(p,"最近紀錄",null,palette.card,null);List<Expense> all=store.all();if(all.isEmpty())p.addView(caption("還沒有紀錄，先記下今天的第一筆。"));else p.addView(caption("點選一筆就能編輯或刪除。"));
        for(int i=0;i<Math.min(30,all.size());i++)p.addView(entryRow(all.get(i),true));return s;
    }
    private static final String[] PLACES={"千位","百位","十位","個位"};
    private static final int[] POWERS={1000,100,10,1};
    private static final String[] DIGITS={"0","1","2","3","4","5","6","7","8","9"};
    private static int quickValue(String text){
        if(!text.matches("[0-9]{1,9}"))return 0;
        return Integer.parseInt(text);
    }
    private View quickLedger(){
        FrameLayout layer=new FrameLayout(this);
        LinearLayout face=hard(palette.card,15);layer.addView(face,new FrameLayout.LayoutParams(-1,-2));
        RadialEntryFan fan=new RadialEntryFan(this,palette.card,palette.ink,palette.accent,palette.yellow);
        layer.addView(fan,new FrameLayout.LayoutParams(-1,-1));
        addWithMargin(face,heading("滑一下，記一筆",17),0,8);
        EditText amount=new EditText(this);
        amount.setSingleLine(true);amount.setTextSize(20);amount.setTextColor(palette.ink);
        amount.setInputType(InputType.TYPE_CLASS_NUMBER);
        amount.setFilters(new InputFilter[]{new InputFilter.LengthFilter(9)});
        amount.setBackground(shape(palette.cream,palette.border,11));amount.setPadding(dp(12),0,dp(12),0);amount.setMinHeight(dp(48));
        amount.setHint("NT$ 金額");amount.setContentDescription("手勢記帳金額，台幣整數");amount.setText(screen.quickAmount);
        addWithMargin(face,amount,0,7);
        TextView result=caption(screen.quickSaved==null?"":screen.quickSaved);
        TextView[] dials=new TextView[4];LinearLayout number=row();
        java.util.function.BiConsumer<Integer,Integer> setDigit=(which,digit)->{
            int previous=quickValue(amount.getText().toString());
            if(previous>9999){result.setText("超過 9,999 元請直接輸入。");return;}
            int place=POWERS[which];int next=previous+(digit-previous/place%10)*place;
            amount.setText(next==0?"":Integer.toString(next));
        };
        for(int i=0;i<4;i++){
            int place=i;TextView button=action("",palette.cream,()->new AlertDialog.Builder(this).setTitle(PLACES[place])
                .setItems(DIGITS,(d,index)->setDigit.accept(place,index)).setNegativeButton("取消",null).show());
            dials[i]=button;weight(number,button);if(i<3)hspace(number,6);
            bindFan(button,face,fan,DIGITS,PLACES[place],null,true,index->{if(index>=0)setDigit.accept(place,index);});
        }
        Runnable updateDigits=()->{
            int n=quickValue(amount.getText().toString());
            for(int j=0;j<4;j++){
                String digit=n>9999?"–":Integer.toString(n/POWERS[j]%10);
                dials[j].setText(digit+" "+PLACES[j]);dials[j].setContentDescription(PLACES[j]+" "+digit);
            }
        };
        updateDigits.run();
        amount.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence text,int start,int count,int after){}
            public void onTextChanged(CharSequence text,int start,int before,int count){screen.quickAmount=text.toString();screen.quickSaved=null;result.setText("");updateDigits.run();}
            public void afterTextChanged(Editable text){}
        });
        addWithMargin(face,number,0,8);
        String[] ordered=orderedExpenseCategories();
        for(int r=0;r<3;r++){
            LinearLayout chips=row();
            for(int c=0;c<6;c++){
                String cat=ordered[r*6+c];String[] detail=ExpenseCategories.details(cat);
                String[] choices=java.util.Arrays.copyOf(detail,detail.length+1);choices[detail.length]="不分細";
                TextView chip=action(cat,palette.card,()->saveQuick(amount,result,cat,null));
                chip.setTextSize(12);chip.setPadding(dp(2),0,dp(2),0);chip.setMaxLines(2);
                chip.setContentDescription("手勢記帳 "+cat);
                weight(chips,chip);if(c<5)hspace(chips,3);
                bindFan(chip,face,fan,choices,cat,()->money(quickValue(amount.getText().toString())),false,index->{
                    if(index!=RadialEntryFan.OUTSIDE)saveQuick(amount,result,cat,index>=0&&index<detail.length?detail[index]:null);
                });
            }
            addWithMargin(face,chips,0,4);
        }
        addWithMargin(face,caption("按住位數，滑到數字再放開。點分類直接記帳；按住滑到細分類再放開，滑出圈外取消。"),5,4);
        result.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);face.addView(result);
        return layer;
    }
    private interface FanChoice{void choose(int index);}
    private void bindFan(TextView button,View face,RadialEntryFan fan,String[] options,String title,java.util.function.Supplier<String> subtitle,boolean digits,FanChoice action){
        button.setOnTouchListener(new View.OnTouchListener(){
            boolean moved;float x0,y0;final int[] origin=new int[2];
            @Override public boolean onTouch(View view,android.view.MotionEvent e){
                if(e.getPointerCount()>1){face.setAlpha(1);fan.close();return true;}
                switch(e.getActionMasked()){
                    case android.view.MotionEvent.ACTION_DOWN:
                        view.getParent().requestDisallowInterceptTouchEvent(true);
                        x0=e.getRawX();y0=e.getRawY();moved=false;
                        fan.getLocationOnScreen(origin);
                        face.setAlpha(0.10f);fan.open(options,title,subtitle==null?null:subtitle.get(),x0-origin[0],y0-origin[1],digits);
                        return true;
                    case android.view.MotionEvent.ACTION_MOVE:
                        moved|=Math.hypot(e.getRawX()-x0,e.getRawY()-y0)>android.view.ViewConfiguration.get(MainActivity.this).getScaledTouchSlop();
                        if(fan.getVisibility()==View.VISIBLE&&moved)fan.update(e.getRawX()-origin[0],e.getRawY()-origin[1]);return true;
                    case android.view.MotionEvent.ACTION_UP:
                        boolean active=fan.getVisibility()==View.VISIBLE;
                        int choice=active&&moved?fan.update(e.getRawX()-origin[0],e.getRawY()-origin[1]):RadialEntryFan.CENTER;
                        face.setAlpha(1);fan.close();view.getParent().requestDisallowInterceptTouchEvent(false);
                        if(active&&moved)action.choose(choice);else if(active&&!digits)view.performClick();
                        return true;
                    case android.view.MotionEvent.ACTION_CANCEL:
                        face.setAlpha(1);fan.close();view.getParent().requestDisallowInterceptTouchEvent(false);return true;
                    default:return true;
                }
            }
        });
    }
    private void saveQuick(EditText input,TextView output,String category,String subcategory){
        int amount=quickValue(input.getText().toString());
        if(amount==0){output.setText("先輸入金額。");return;}
        long now=System.currentTimeMillis();
        Expense e=new Expense(now,taipeiDate(now,"yyyy-MM-dd"),amount,category,"",now);
        e.spentAt=now;e.subcategory=subcategory;
        if(!store.addNew(e)){output.setText("沒有存成功，請再試一次。");return;}
        input.setText("");hideKeyboard();
        screen.quickSaved="已存 "+money(amount)+" · "+category+(subcategory==null?"":" · "+subcategory);
        renderHere();celebrateLedger(false);
    }
    private void openReview(LedgerStats.Period period,int offset){
        Screen next=new Screen(REVIEW);next.statsPeriod=period;next.statsOffset=offset;open(next);
    }
    private View buildReview(){
        Screen owner=screen;LinearLayout layout=vertical();layout.setPadding(dp(16),dp(10),dp(16),dp(12));
        long savings=0;
        for(Map.Entry<String,Integer> row:cart.entrySet()){
            Catalog.Product item=visibleProduct(row.getKey());
            if(item!=null)savings+=Math.max(0L,(long)item.average-item.price)*row.getValue();
        }
        List<ReviewStory.Page> story=ReviewStory.build(owner.statsPeriod,owner.statsOffset,java.time.LocalDate.now(SiteEvents.TAIPEI),store.all(),
            footprints.top(visibleProducts()),footprints.distinct(),footprints.opens(),footprints.eventCount(),footprints.latestEvent(),savings);
        ReviewPlayer player=new ReviewPlayer(this,story,owner.reviewIndex,index->owner.reviewIndex=index);
        layout.addView(player,new LinearLayout.LayoutParams(-1,0,1));
        LinearLayout step=row();
        weight(step,action("上一段",palette.card,()->player.step(-1)));hspace(step,5);
        weight(step,action("播放／暫停",palette.card,()->player.pause(!player.paused())));hspace(step,5);weight(step,action("下一段",palette.card,()->player.step(1)));
        addWithMargin(layout,step,5,5);
        TextView image=action("分享這段成圖片",palette.yellow,null);
        TextView movie=action("分享完整影片",palette.card,null);
        image.setOnClickListener(v->queueReviewExport(owner,player,image,movie,false));
        movie.setOnClickListener(v->queueReviewExport(owner,player,image,movie,true));
        addWithMargin(layout,image,0,5);
        addWithMargin(layout,movie,0,5);
        addWithMargin(layout,caption("點左回上段 · 點右跳下段 · 左右滑也可以"),3,2);
        return layout;
    }
    private void queueReviewExport(Screen owner,ReviewPlayer player,TextView image,TextView movie,boolean video){
        image.setEnabled(false);movie.setEnabled(false);player.sharing(true);
        if(video)movie.setText("影片產生中 0%");
        ReviewStory.Page page=player.page();List<ReviewStory.Page> story=player.pages();
        java.util.concurrent.atomic.AtomicBoolean cancelled=new java.util.concurrent.atomic.AtomicBoolean();
        View.OnAttachStateChangeListener detach=new View.OnAttachStateChangeListener(){
            public void onViewAttachedToWindow(View ignored){}
            public void onViewDetachedFromWindow(View ignored){cancelled.set(true);}
        };
        player.addOnAttachStateChangeListener(detach);
        Context context=getApplicationContext();
        REVIEW_EXPORTS.execute(()->{
            File created=null;
            try{
                if(video)created=ReviewMovie.export(context,story,cancelled::get,progress->runOnUiThread(()->{
                    if(!cancelled.get()&&screen==owner)movie.setText("影片產生中 "+Math.min(99,progress)+"%");
                }));
                else if(!cancelled.get())created=ReviewExport.image(context,page);
            }catch(Exception ignored){}
            File ready=created;
            runOnUiThread(()->{
                player.removeOnAttachStateChangeListener(detach);
                if(cancelled.get()||screen!=owner||isFinishing()||isDestroyed()){if(ready!=null)ready.delete();return;}
                image.setEnabled(true);movie.setEnabled(true);movie.setText("分享完整影片");
                if(ready==null){player.sharing(false);toast(video?"影片沒有產生成功，請再試一次。":"圖片沒有產生成功，請再試一次。");return;}
                Runnable share=()->{
                    player.sharing(false);
                    if(screen!=owner||isFinishing()||isDestroyed()){ready.delete();return;}
                    try{startActivity(ReviewExport.chooser(this,ready,video?"video/mp4":"image/png",video?"分享完整回顧":"分享這段回顧"));}
                    catch(RuntimeException failure){ready.delete();toast("無法開啟分享");}
                };
                if(activityForeground&&!LOCK_SESSION.locked(appLock.enabled()))share.run();else{
                    clearPendingReviewShare();pendingReviewFile=ready;pendingReviewShare=share;
                }
            });
        });
    }
    private void clearPendingReviewShare(){
        if(pendingReviewFile!=null)pendingReviewFile.delete();
        pendingReviewFile=null;pendingReviewShare=null;
    }
    @Override protected void onResume(){
        super.onResume();activityForeground=true;
        LOCK_SESSION.foreground(android.os.SystemClock.elapsedRealtime());updateLockDisplay();
        resumePendingShare();
    }
    private void resumePendingShare(){
        if(!activityForeground||LOCK_SESSION.locked(appLock.enabled()))return;
        Runnable share=pendingReviewShare;
        if(share!=null){pendingReviewShare=null;pendingReviewFile=null;share.run();}
    }
    @Override protected void onPause(){activityForeground=false;if(reviewDialog!=null)reviewDialog.dismiss();removeCelebration();if(appLock.enabled())hideAppBehindCover();super.onPause();}
    @Override protected void onDestroy(){
        clearPendingReviewShare();deviceAuthorization=null;cancelGoogleAttempt();if(membership!=null)membership.signOut();
        if(!isChangingConfigurations())LOCK_SESSION.reset();
        super.onDestroy();
    }
    private void buildLockSettings(LinearLayout card){
        addWithMargin(card,heading("生物辨識鎖定 App",17),0,5);
        card.addView(caption("離開 App 超過 15 分鐘再回來，或完全關掉再開時需要解鎖。主畫面小工具不受影響。"));
        addWithMargin(card,action(appLock.biometric()?"關閉生物辨識鎖定":"開啟生物辨識鎖定",palette.cream,()->{
            boolean enable=!appLock.biometric();
            if(enable&&!biometricsReady()){toast("請先在 Android 設定啟用支援的生物辨識，再試一次。");return;}
            authorizeDevice(enable?"開啟 App 生物辨識鎖定":"關閉 App 生物辨識鎖定",()->{
                if(!appLock.setBiometric(enable)){toast("沒有儲存成功，請再試一次");return;}
                afterLockSetting();
            });
        }),9,6);
        divider(card);
        addWithMargin(card,heading("自訂 App 密碼",17),0,6);
        card.addView(caption("獨立的六位數密碼。生物辨識不可用時可使用，也可單獨開啟。仍可用裝置螢幕鎖驗證。"));
        addWithMargin(card,action(appLock.pinEnabled()?"更改 App 密碼":"設定 App 密碼",palette.peach,()->{
            String reason=appLock.pinEnabled()?"更改 App 密碼":"設定 App 密碼";
            authorizeDevice(reason,()->{if(!LOCK_SESSION.locked(appLock.enabled()))showPinDialog(true);});
        }),9,6);
        if(appLock.pinEnabled())addWithMargin(card,action("關閉 App 密碼",palette.card,()->authorizeDevice("關閉 App 密碼",()->{
            if(!appLock.disablePin()){toast("沒有關閉成功，請再試一次");return;}
            afterLockSetting();
        })),0,4);
    }
    private void afterLockSetting(){LOCK_SESSION.allow();updateLockDisplay();renderHere();}
    private boolean biometricsReady(){
        return androidx.biometric.BiometricManager.from(this).canAuthenticate(androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG)
            ==androidx.biometric.BiometricManager.BIOMETRIC_SUCCESS;
    }
    @SuppressWarnings("deprecation") private void authorizeDevice(String reason,Runnable action){
        if(deviceAuthorization!=null||biometricPrompt!=null||pinBusy)return;
        android.app.KeyguardManager keyguard=getSystemService(android.app.KeyguardManager.class);
        if(keyguard==null||!keyguard.isDeviceSecure()){toast("請先在 Android 設定螢幕鎖定方式。");return;}
        Intent request=keyguard.createConfirmDeviceCredentialIntent(reason,"使用這台 Android 裝置的螢幕鎖驗證");
        if(request==null){toast("無法開啟裝置驗證");return;}
        deviceAuthorization=action;deviceAuthorizationOwner=screen;
        try{startActivityForResult(request,DEVICE_AUTH);}catch(RuntimeException failure){deviceAuthorization=null;deviceAuthorizationOwner=null;toast("無法開啟裝置驗證");}
    }
    private void unlockBiometric(){
        if(!LOCK_SESSION.locked(appLock.enabled())||biometricPrompt!=null||deviceAuthorization!=null||pinBusy)return;
        if(!biometricsReady()){toast("生物辨識目前不可用，可以使用其他方式解鎖。");return;}
        int epoch=++authEpoch;
        biometricPrompt=new androidx.biometric.BiometricPrompt(this,androidx.core.content.ContextCompat.getMainExecutor(this),new androidx.biometric.BiometricPrompt.AuthenticationCallback(){
            @Override public void onAuthenticationSucceeded(androidx.biometric.BiometricPrompt.AuthenticationResult result){
                if(authEpoch!=epoch||isFinishing()||isDestroyed())return;
                biometricPrompt=null;unlockApp();
            }
            @Override public void onAuthenticationError(int code,CharSequence detail){
                if(authEpoch!=epoch)return;biometricPrompt=null;
                if(code!=androidx.biometric.BiometricPrompt.ERROR_USER_CANCELED&&code!=androidx.biometric.BiometricPrompt.ERROR_NEGATIVE_BUTTON&&code!=androidx.biometric.BiometricPrompt.ERROR_CANCELED)
                    toast("沒有完成生物辨識，可以使用其他方式解鎖。");
            }
        });
        androidx.biometric.BiometricPrompt.PromptInfo info=new androidx.biometric.BiometricPrompt.PromptInfo.Builder()
            .setTitle("解鎖省錢屁孩").setAllowedAuthenticators(androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .setNegativeButtonText("取消").build();
        try{biometricPrompt.authenticate(info);}catch(RuntimeException unsupported){biometricPrompt=null;toast("無法啟動生物辨識");}
    }
    private void unlockApp(){
        LOCK_SESSION.allow();updateLockDisplay();resumePendingShare();
    }
    private void removeCelebration(){if(celebration!=null&&appHost!=null){appHost.removeView(celebration);celebration=null;}}
    private void celebrateLedger(boolean edit){
        if(!activityForeground||LOCK_SESSION.locked(appLock.enabled())||appHost==null)return;
        removeCelebration();
        LinearLayout banner=row();banner.setPadding(dp(9),dp(4),dp(12),dp(4));banner.setBackground(hardBg(palette.peach,13));
        banner.addView(new PiggyScene(this,PiggyScene.Pose.SUCCESS,true),new LinearLayout.LayoutParams(dp(73),dp(62)));hspace(banner,7);
        weight(banner,heading(edit?"記帳修改已儲存":"已記下一筆！",17));
        banner.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
        FrameLayout.LayoutParams position=new FrameLayout.LayoutParams(dp(240),dp(75),Gravity.TOP|Gravity.CENTER_HORIZONTAL);position.topMargin=dp(73);
        celebration=banner;appHost.addView(banner,position);
        banner.postDelayed(()->{if(celebration==banner)removeCelebration();},2400);
    }
    private void hideAppBehindCover(){
        if(appHost==null)return;
        removeCelebration();
        if(lockCover!=null)appHost.removeView(lockCover);
        View curtain=new View(this);curtain.setBackgroundColor(palette.bg);
        lockCover=curtain;appBody.setVisibility(View.INVISIBLE);appHost.addView(curtain,new FrameLayout.LayoutParams(-1,-1));
    }
    private void updateLockDisplay(){
        if(appHost==null)return;
        if(appLock.enabled())getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
        else getWindow().clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
        if(lockCover!=null){appHost.removeView(lockCover);lockCover=null;}
        boolean locked=LOCK_SESSION.locked(appLock.enabled());
        appBody.setVisibility(locked?View.INVISIBLE:View.VISIBLE);
        if(!locked)return;
        ScrollView scroll=page();scroll.setFillViewport(true);scroll.setBackgroundColor(palette.bg);
        LinearLayout outer=column(scroll);outer.setGravity(Gravity.CENTER);
        LinearLayout card=hard(palette.card,18);
        ImageView badge=icon(R.drawable.smk_guide,palette.ink);badge.setPadding(dp(12),dp(12),dp(12),dp(12));badge.setBackground(shape(palette.cream,palette.border,26));
        LinearLayout.LayoutParams symbol=new LinearLayout.LayoutParams(dp(58),dp(58));symbol.gravity=Gravity.CENTER_HORIZONTAL;card.addView(badge,symbol);
        TextView title=heading("省錢屁孩已鎖定",22);title.setGravity(Gravity.CENTER);addWithMargin(card,title,10,5);
        TextView hint=caption("解鎖後才會顯示這支手機上的資料。");hint.setGravity(Gravity.CENTER);addWithMargin(card,hint,0,11);
        if(appLock.biometric())addWithMargin(card,action("使用生物辨識解鎖",palette.yellow,this::unlockBiometric),0,6);
        if(appLock.pinEnabled())addWithMargin(card,action("輸入 App 密碼",palette.yellow,()->showPinDialog(false)),0,6);
        addWithMargin(card,action("用裝置螢幕鎖解鎖",palette.card,()->authorizeDevice("解鎖省錢屁孩",this::unlockApp)),0,4);
        outer.addView(card,new LinearLayout.LayoutParams(-1,-2));
        lockCover=scroll;appHost.addView(scroll,new FrameLayout.LayoutParams(-1,-1));
    }
    private EditText pinField(String hint){
        EditText input=new EditText(this){@Override public boolean onTextContextMenuItem(int id){return false;}};
        input.setHint(hint);input.setContentDescription(hint);input.setSingleLine(true);
        input.setInputType(InputType.TYPE_CLASS_NUMBER|InputType.TYPE_NUMBER_VARIATION_PASSWORD);
        input.setFilters(new InputFilter[]{new InputFilter.LengthFilter(6)});
        input.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        input.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        input.setSaveEnabled(false);input.setLongClickable(false);return input;
    }
    private static char[] takePin(EditText input){Editable text=input.getText();char[] copy=new char[text.length()];text.getChars(0,text.length(),copy,0);text.clear();return copy;}
    private void showPinDialog(boolean setup){
        if(isFinishing()||isDestroyed()||pinBusy||pinDialog!=null||biometricPrompt!=null||deviceAuthorization!=null)return;
        if(setup==LOCK_SESSION.locked(appLock.enabled()))return;
        if(!setup&&appLock.remainingSeconds()>0){toast("請等 "+appLock.remainingSeconds()+" 秒再試 App 密碼。");return;}
        ScrollView scroll=page();LinearLayout form=column(scroll);
        EditText first=pinField(setup?"輸入新的六位數 App 密碼":"輸入六位數 App 密碼");
        EditText confirm=setup?pinField("再輸入一次 App 密碼"):null;
        addWithMargin(form,first,0,9);if(confirm!=null)addWithMargin(form,confirm,0,9);
        TextView status=caption(setup?"不要用全部相同或連續的數字。":"");status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);form.addView(status);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle(setup?"設定 App 密碼":"輸入 App 密碼").setView(scroll)
            .setNegativeButton("取消",null).setPositiveButton(setup?"儲存":"解鎖",null).create();
        pinDialog=dialog;dialog.setOnDismissListener(d->{if(pinDialog==dialog){pinDialog=null;authEpoch++;}first.getText().clear();if(confirm!=null)confirm.getText().clear();});
        dialog.show();if(dialog.getWindow()!=null)dialog.getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(button->{
            char[] pin=takePin(first), repeated=confirm==null?null:takePin(confirm);
            if((setup&&!LocalAppLock.eligible(pin))||(!setup&&!LocalAppLock.valid(pin))){
                java.util.Arrays.fill(pin,'\0');if(repeated!=null)java.util.Arrays.fill(repeated,'\0');status.setText("請輸入有效的六位數 App 密碼。");return;
            }
            if(repeated!=null){boolean same=java.util.Arrays.equals(pin,repeated);java.util.Arrays.fill(repeated,'\0');if(!same){java.util.Arrays.fill(pin,'\0');status.setText("兩次輸入不同，請重試。");return;}}
            pinBusy=true;button.setEnabled(false);int epoch=++authEpoch;
            PIN_IO.execute(()->{
                LocalAppLock.Record record=null;boolean matched=false,problem=false;
                try{if(setup)record=LocalAppLock.make(pin);else matched=appLock.matches(pin);}catch(Exception ignored){problem=true;}
                finally{java.util.Arrays.fill(pin,'\0');}
                LocalAppLock.Record ready=record;boolean ok=matched,failed=problem;
                runOnUiThread(()->{
                    pinBusy=false;
                    if(pinDialog!=dialog||epoch!=authEpoch||isFinishing()||isDestroyed()||!activityForeground)return;
                    button.setEnabled(true);
                    if(failed){status.setText("無法讀取或儲存 App 密碼，請使用裝置螢幕鎖驗證。");return;}
                    if(setup){
                        if(ready==null||!appLock.store(ready)){status.setText("無法儲存 App 密碼，請再試一次。");return;}
                        dialog.dismiss();afterLockSetting();return;
                    }
                    if(ok){dialog.dismiss();unlockApp();return;}
                    long wait=appLock.remainingSeconds();status.setText(wait>0?"請等 "+wait+" 秒再試，或使用裝置螢幕鎖。":"App 密碼不正確。");
                });
            });
        });
    }
    private void launchReceiptCamera(){
        if(receiptScanner!=null||!RECEIPT.equals(screen.kind)||screen.receiptBusy)return;
        if(checkSelfPermission(android.Manifest.permission.CAMERA)!=PackageManager.PERMISSION_GRANTED){
            receiptPermissionOwner=screen;
            requestPermissions(new String[]{android.Manifest.permission.CAMERA},RECEIPT_CAMERA_PERMISSION);return;
        }
        showReceiptScanner();
    }
    private void showReceiptScanner(){
        if(receiptScanner!=null||!RECEIPT.equals(screen.kind)||screen.receiptBusy||isFinishing()||isDestroyed())return;
        Screen owner=screen;
        android.app.Dialog dialog=new android.app.Dialog(this);
        receiptScanner=dialog;
        LinearLayout layout=vertical();layout.setBackgroundColor(palette.bg);layout.setPadding(dp(16),dp(14),dp(16),dp(16));
        LinearLayout header=row();LinearLayout titles=vertical();titles.addView(heading("掃描紙本發票",22));titles.addView(caption("左右兩個 QR Code 一起入鏡"));weight(header,titles);
        TextView cross=action("×",palette.peach,dialog::dismiss);cross.setContentDescription("取消掃描");header.addView(cross,new LinearLayout.LayoutParams(dp(48),dp(48)));
        addWithMargin(layout,header,0,12);
        FrameLayout camera=new FrameLayout(this);camera.setBackground(shape(0xFF181611,palette.ink,15));camera.setClipToOutline(true);
        android.view.TextureView texture=new android.view.TextureView(this);
        texture.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        camera.addView(texture,new FrameLayout.LayoutParams(-1,-1));
        View guide=new View(this){
            final Paint line=new Paint(Paint.ANTI_ALIAS_FLAG);
            @Override protected void onDraw(Canvas canvas){
                float w=getWidth()-2*dp(22),h=w/2f;if(w<=0||h>getHeight())return;
                float top=(getHeight()-h)/2f;
                line.setColor(palette.yellow);line.setStyle(Paint.Style.STROKE);line.setStrokeWidth(dp(2));
                line.setPathEffect(new android.graphics.DashPathEffect(new float[]{dp(8),dp(6)},0));
                canvas.drawRoundRect(dp(22),top,dp(22)+w,top+h,dp(12),dp(12),line);
            }
        };
        guide.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);camera.addView(guide,new FrameLayout.LayoutParams(-1,-1));
        TextView loading=label("正在準備相機…",15,0xFFFFFFFF,Typeface.BOLD);loading.setGravity(Gravity.CENTER);
        loading.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);camera.addView(loading,new FrameLayout.LayoutParams(-1,-1));
        layout.addView(camera,new LinearLayout.LayoutParams(-1,0,1f));
        addWithMargin(layout,caption("一次放一張發票。讀到兩個 QR 後會自動進入確認，不會上傳。"),10,5);
        dialog.setContentView(layout);dialog.show();
        android.view.Window window=dialog.getWindow();
        if(window!=null){window.setBackgroundDrawableResource(android.R.color.transparent);window.setLayout(-1,Math.max(dp(255),(int)(getResources().getDisplayMetrics().heightPixels*.75f)));}
        Runnable closeCamera=startReceiptPreview(texture,new ReceiptLiveCamera.Listener(){
            public void previewReady(){if(receiptScanner==dialog)loading.setVisibility(View.GONE);}
            public void complete(ReceiptQr receipt){
                if(receiptScanner!=dialog||!dialog.isShowing()||screen!=owner||isFinishing()||isDestroyed())return;
                dialog.dismiss();
                if(receipt!=null){owner.receipt=receipt;owner.receiptByItems=receipt.complete;owner.receiptMessage=null;}
                else owner.receiptMessage="暫時無法使用相機，可以從相簿選發票。";
                renderHere();
            }
        });
        dialog.setOnDismissListener(ignored->{if(receiptScanner==dialog)receiptScanner=null;closeCamera.run();});
    }
    Runnable startReceiptPreview(android.view.TextureView texture,ReceiptLiveCamera.Listener listener){
        return new ReceiptLiveCamera(texture,listener)::close;
    }
    @Override protected void onStop(){
        if(!isChangingConfigurations()){
            LOCK_SESSION.background(android.os.SystemClock.elapsedRealtime());
            authEpoch++;
            if(biometricPrompt!=null){biometricPrompt.cancelAuthentication();biometricPrompt=null;}
            if(pinDialog!=null){pinDialog.dismiss();pinDialog=null;}
        }
        if(receiptScanner!=null){android.app.Dialog dialog=receiptScanner;receiptScanner=null;dialog.dismiss();}
        super.onStop();
    }
    private void chooseReceiptPhoto(){
        Intent pick=new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
        try{startActivityForResult(pick,REQ_RECEIPT_PHOTO);}catch(android.content.ActivityNotFoundException ignored){toast("無法開啟選圖介面");}
    }
    private void scanReceipt(Uri uri){
        Screen owner=screen;
        if(owner.receiptBusy)return;
        owner.receipt=null;owner.receiptMessage=null;owner.receiptBusy=true;renderHere();
        RECEIPT_QUEUE.execute(()->{
            ReceiptQr result=null;
            try{result=ReceiptPhoto.decode(getContentResolver(),uri);}catch(Exception ignored){ }
            ReceiptQr decoded=result;
            runOnUiThread(()->{
                if(isFinishing()||isDestroyed()||screen!=owner)return;
                owner.receiptBusy=false;owner.receipt=decoded;owner.receiptByItems=decoded!=null&&decoded.complete;
                owner.receiptMessage=decoded==null?"無法辨識，請讓同一張發票的兩個 QR Code 都清楚入鏡。":null;renderHere();
            });
        });
    }
    private View buildReceipt(){
        ScrollView scroll=page();LinearLayout column=column(scroll);Screen route=screen;
        addWithMargin(column,heading("紙本發票記帳",24),0,8);
        addWithMargin(column,caption("同一張台灣紙本電子發票的兩個 QR Code 要一起入鏡。這個 App 在手機上辨識，不會上傳照片。"),0,12);
        if(route.receiptMessage!=null)addWithMargin(column,banner(route.receiptMessage),0,10);
        if(route.receiptBusy){addWithMargin(column,caption("正在讀取照片中的 QR Code…"),0,9);return scroll;}
        ReceiptQr receipt=route.receipt;
        if(receipt==null){
            addWithMargin(column,action("一次掃兩個 QR Code",palette.yellow,this::launchReceiptCamera),0,9);
            addWithMargin(column,action("從相簿選發票",palette.card,this::chooseReceiptPhoto),0,9);
            return scroll;
        }
        LinearLayout total=hard(palette.card,14);total.addView(caption("發票總額"));
        addWithMargin(total,heading(money(receipt.total),25),3,4);total.addView(caption(receipt.number+" · "+receipt.date));
        if(!receipt.complete)addWithMargin(total,caption("讀到 "+receipt.items.size()+" / "+receipt.expectedCount+" 項；品項不完整或合計不符，只能記總額。"),4,0);
        addWithMargin(column,total,0,13);
        if(receipt.complete){
            LinearLayout modes=row();
            weight(modes,action("逐項分類",route.receiptByItems?palette.yellow:palette.card,()->{route.receiptByItems=true;renderHere();}));hspace(modes,8);
            weight(modes,action("整張分類",route.receiptByItems?palette.card:palette.yellow,()->{route.receiptByItems=false;renderHere();}));
            addWithMargin(column,modes,0,10);
        }
        List<Spinner> selected=new ArrayList<>();
        String[] choices=new String[CATS.length+1];choices[0]="選分類";System.arraycopy(CATS,0,choices,1,CATS.length);
        int count=route.receiptByItems?receipt.items.size():1;
        for(int i=0;i<count;i++){
            ReceiptQr.Item item=route.receiptByItems?receipt.items.get(i):null;
            LinearLayout card=hard(palette.card,12);card.addView(heading(item==null?"整張分類":item.name,16));
            if(item!=null)addWithMargin(card,caption(money(item.amount)),3,2);
            Spinner category=spinner(choices,0);category.setContentDescription(item==null?"整張發票分類":item.name+" 分類");
            card.addView(category);selected.add(category);addWithMargin(column,card,0,10);
        }
        addWithMargin(column,caption("逐項和整張只能擇一，按下確認才會入帳。"),0,8);
        addWithMargin(column,action("確認入帳 "+money(receipt.total),palette.yellow,()->{
            List<String> categories=new ArrayList<>();
            for(Spinner field:selected){int choice=field.getSelectedItemPosition();if(choice<1){toast("請先確認分類");return;}categories.add(choices[choice]);}
            switch(store.saveReceipt(receipt,route.receiptByItems,categories)){
                case SAVED: route.receipt=null;route.receiptMessage="已入帳 "+count+" 筆，合計 "+money(receipt.total)+"。";renderHere();break;
                case DUPLICATE:toast("這張發票已入帳，沒有重複記帳。");break;
                default:toast("未能儲存，沒有加入任何品項。");break;
            }
        }),0,8);
        addWithMargin(column,action("重新掃描發票",palette.card,()->{route.receipt=null;route.receiptMessage=null;renderHere();}),0,10);
        return scroll;
    }
    private boolean questionScreen(){return INTRO.equals(screen.kind)||PREF.equals(screen.kind)||CONSENT.equals(screen.kind)||TOUR.equals(screen.kind)||LOGIN.equals(screen.kind);}
    private java.util.Set<String> preferredTags(){return appPrefs().getStringSet("preferred_tags",java.util.Collections.emptySet());}
    private int budget(){return appPrefs().getInt("shopping_budget",0);}
    private Screen newPreferences(){
        Screen next=new Screen(PREF);next.prefGoal=goal();next.prefTags.addAll(preferredTags());
        next.prefTopic=appPrefs().getInt("featured_topic",-1);next.prefSort=appPrefs().getInt("browse_preference",0);
        next.prefQuick=appPrefs().getString("quick_category","");next.prefBudget=budget()>0?Integer.toString(budget()):"";
        return next;
    }
    private void choosePref(String title,String[] options,int selected,String key,int defaultValue){
        String[] labels=new String[options.length+1];labels[0]="未設定";System.arraycopy(options,0,labels,1,options.length);
        new AlertDialog.Builder(this).setTitle(title).setSingleChoiceItems(labels,Math.max(0,selected+1),(dialog,index)->{
            appPrefs().edit().putInt(key,index==0?defaultValue:(defaultValue==-1?index-1:index)).apply();dialog.dismiss();renderHere();
        }).setNegativeButton("取消",null).show();
    }
    private void moveQuestion(int step){
        if(preferenceBudgetField!=null)screen.prefBudget=preferenceBudgetField.getText().toString();
        screen.prefStep=Math.max(0,Math.min(5,step));screen.scroll=0;hideKeyboard();render();
    }
    private void clearQuestion(int step){
        switch(step){
            case 0:screen.prefGoal="";break;case 1:screen.prefTags.clear();break;case 2:screen.prefTopic=-1;break;
            case 3:screen.prefSort=0;break;case 4:screen.prefQuick="";break;default:screen.prefBudget="";
        }
    }
    private View buildPreference(boolean intro){
        ScrollView scroll=page();LinearLayout body=column(scroll);int step=screen.prefStep;
        LinearLayout progress=row();weight(progress,heading("第 "+(step+1)+" / 6 題",15));
        progress.addView(action("略過剩餘題目",palette.card,()->{for(int i=step;i<6;i++)clearQuestion(i);finishPreferences(false);}));
        addWithMargin(body,progress,5,7);LinearLayout markers=row();markers.setContentDescription("問答進度，第 "+(step+1)+" 題，共六題");
        for(int i=0;i<6;i++){View mark=new View(this);mark.setBackground(shape(i<=step?palette.yellow:palette.cream,i==step?palette.ink:0,8));markers.addView(mark,new LinearLayout.LayoutParams(0,dp(7),1));if(i<5)hspace(markers,6);}
        addWithMargin(body,markers,0,18);
        switch(step){
            case 0:
                questionTitle(body,"你下載這個 App，最想做什麼？","首頁會照你的答案排序，之後隨時可以改。");
                preferenceOption(body,"想省錢",screen.prefGoal.equals("save"),()->{screen.prefGoal="save";renderHere();});
                preferenceOption(body,"想挖好康",screen.prefGoal.equals("deals"),()->{screen.prefGoal="deals";renderHere();});break;
            case 1:
                questionTitle(body,"平常最想省哪一類？","可以複選。選過的分類會在首頁各區優先出現。");
                for(String tag:RecommendationPolicy.TAGS)preferenceOption(body,tag,screen.prefTags.contains(tag),()->{if(!screen.prefTags.remove(tag))screen.prefTags.add(tag);renderHere();});break;
            case 2:
                questionTitle(body,"平常想逛哪種好康？","你選的入口會排在逛好康上方。");
                for(int i=0;i<Catalog.TOPICS.length;i++){int next=i;preferenceOption(body,Catalog.TOPICS[i],screen.prefTopic==i,()->{screen.prefTopic=next;renderHere();});}break;
            case 3:
                questionTitle(body,"想怎麼看商品？","可以先看低價商品，也可以依偏好看推薦。");
                for(int i=1;i<RecommendationPolicy.SORT.length;i++){int next=i;preferenceOption(body,RecommendationPolicy.SORT[i],screen.prefSort==i,()->{screen.prefSort=next;renderHere();});}break;
            case 4:
                questionTitle(body,"記帳最常用哪個分類？","把常用分類排到第一格，不會自動選取或記帳。");
                LinearLayout pair=null;
                for(int i=0;i<CATS.length;i++){
                    String cat=CATS[i];if(i%3==0){pair=row();addWithMargin(body,pair,0,5);}else hspace(pair,5);
                    TextView option=action(cat,cat.equals(screen.prefQuick)?palette.yellow:palette.card,()->{screen.prefQuick=cat;renderHere();});option.setSelected(cat.equals(screen.prefQuick));weight(pair,option);
                }break;
            default:
                questionTitle(body,"每月網購預算大約多少？","可選填。首頁會對照你的購物支出，不會自動扣款，也不會發出超支通知。");
                LinearLayout fieldBox=hard(palette.card,14);fieldBox.addView(caption("每月網購預算（台幣）"));
                EditText input=targetField(0);preferenceBudgetField=input;input.setText(screen.prefBudget);input.setHint("例如 3000 元");input.setContentDescription("每月購物預算，台幣");
                fieldBox.addView(input);addWithMargin(body,fieldBox,0,7);
        }
        addWithMargin(body,action(step==5?(intro?"開始逛":"儲存偏好"):"下一題",palette.yellow,()->{
            if(step==5)finishPreferences(true);else moveQuestion(step+1);
        }),5,8);
        LinearLayout controls=row();TextView previous=action("上一題",palette.card,()->moveQuestion(step-1));previous.setEnabled(step>0);weight(controls,previous);hspace(controls,8);
        weight(controls,action("略過這題",palette.card,()->{clearQuestion(step);if(step==5)finishPreferences(false);else moveQuestion(step+1);}));
        addWithMargin(body,controls,0,8);addWithMargin(body,caption("答案只存在這支手機，之後可從「設定」修改。"),3,4);return scroll;
    }
    private void questionTitle(LinearLayout body,String question,String note){addWithMargin(body,heading(question,25),0,6);addWithMargin(body,caption(note),0,12);}
    private void preferenceOption(LinearLayout body,String name,boolean checked,Runnable act){
        TextView option=action(name,checked?palette.yellow:palette.card,act);option.setSelected(checked);addWithMargin(body,option,0,6);
    }
    private void finishPreferences(boolean readField){
        if(readField&&preferenceBudgetField!=null)screen.prefBudget=preferenceBudgetField.getText().toString();
        String raw=screen.prefBudget.trim();
        if(!raw.isEmpty()&&(!raw.matches("[0-9]{1,7}")||Integer.parseInt(raw)<1)){
            if(preferenceBudgetField!=null)preferenceBudgetField.setError("請輸入大於 0 的台幣整數，或選擇略過");return;
        }
        boolean isIntro=INTRO.equals(screen.kind);
        appPrefs().edit().putBoolean("onboarded",true).putString("goal",screen.prefGoal).putStringSet("preferred_tags",new java.util.LinkedHashSet<>(screen.prefTags))
            .putInt("featured_topic",screen.prefTopic).putInt("browse_preference",screen.prefSort).putString("quick_category",screen.prefQuick)
            .putInt("shopping_budget",raw.isEmpty()?0:Integer.parseInt(raw)).apply();widgetDeferredOnboarding=false;
        if(isIntro){screen=new Screen(TOUR);render();}else goBack();
    }
    private void finishTour(){appPrefs().edit().putBoolean("tour_done",true).apply();showTab(0);maybeAskForPriceNotifications();}
    private View buildTour(){
        ScrollView scroll=page();LinearLayout body=column(scroll);
        int page=Math.max(0,Math.min(3,screen.tourIndex));
        String[] titles={"逛好康","滑一下就記一筆","手機載具放桌面","動畫回顧你的足跡"};
        String[] notes={"在好康日曆查看優惠，逛逛價格走勢、歷史低點與最新收錄。","用數字轉盤輸入金額。點分類直接記帳，也可以滑到細分類。","手動開啟 Android 主畫面小工具，結帳直接給店員掃條碼。","播放週、月、年回顧，也能把單段做成圖片，或分享完整影片。"};
        int[] icons={R.drawable.smk_nav_bag,R.drawable.smk_book,R.drawable.smk_barcode,R.drawable.smk_clock};
        LinearLayout header=row();weight(header,heading("導覽 "+(page+1)+" / 4",16));header.addView(action("略過導覽",palette.card,this::finishTour));addWithMargin(body,header,5,14);
        LinearLayout hero=hard(palette.peach,20);ImageView symbol=icon(icons[page],palette.ink);symbol.setPadding(dp(19),dp(19),dp(19),dp(19));symbol.setBackground(shape(palette.yellow,palette.ink,22));
        LinearLayout.LayoutParams badge=new LinearLayout.LayoutParams(dp(88),dp(88));badge.gravity=Gravity.CENTER_HORIZONTAL;hero.addView(symbol,badge);
        TextView title=heading(titles[page],25);title.setGravity(Gravity.CENTER);addWithMargin(hero,title,19,8);
        TextView note=caption(notes[page]);note.setGravity(Gravity.CENTER);addWithMargin(hero,note,0,12);addWithMargin(body,hero,12,14);
        addWithMargin(body,action(page==3?"開始使用":"下一步",palette.yellow,()->{if(page==3)finishTour();else{screen.tourIndex++;renderHere();}}),0,8);
        if(page>0)addWithMargin(body,action("上一步",palette.card,()->{screen.tourIndex--;renderHere();}),0,5);
        return scroll;
    }
    private View buildDeals(){
        ScrollView s=page();LinearLayout p=column(s);
        addWithMargin(p,banner(live()?"商品與價格來自酷澎，每小時同步；點進商品可用分潤連結購買。":"商品資料尚未同步；好康日曆會另外讀取網站優惠。"),0,12);
        addWithMargin(p,heading("今天想逛什麼？",26),0,4);
        addWithMargin(p,caption("挑一個類型進去，或繼續往下滑看商品。"),0,12);
        int first=appPrefs().getInt("featured_topic",-1);
        java.util.List<Integer> topics=new ArrayList<>();if(first>=0&&first<Catalog.TOPICS.length)topics.add(first);
        for(int i=0;i<Catalog.TOPICS.length;i++)if(!topics.contains(i))topics.add(i);
        for(int topic:topics){int i=topic;LinearLayout c=hard(palette.card,10);LinearLayout r=row();
            ImageView iv=icon(Catalog.TOPIC_ICONS[i],palette.ink);iv.setBackground(shape(palette.yellow,0,10));iv.setPadding(dp(7),dp(7),dp(7),dp(7));r.addView(iv,new LinearLayout.LayoutParams(dp(39),dp(39)));hspace(r,11);
            LinearLayout info=vertical();info.addView(heading(Catalog.TOPICS[i],16));info.addView(caption(Catalog.TOPIC_NOTES[i]));weight(r,info);
            r.addView(icon(R.drawable.smk_arrow,palette.ink),new LinearLayout.LayoutParams(dp(21),dp(24)));c.addView(r);c.setOnClickListener(v->{Screen next=new Screen(TOPIC);next.cat=topic;open(next);});addWithMargin(p,c,0,7);
        }
        section(p,"探索商品","篩選與排序",palette.card,this::filter);
        categoryRail(p);
        if(screen.cat<0||screen.cat>=visibleCategories().length)screen.cat=0;
        if(screen.cat!=0||screen.lowOnly||screen.sort!=0)addWithMargin(p,caption(visibleCategories()[screen.cat]+" · "+Catalog.SORTS[screen.sort]+(screen.lowOnly?" · 近 30 天最低":"")),0,7);
        List<Catalog.Product> list=visibleSelection("",screen.cat,screen.sort,screen.lowOnly);
        if(screen.sort==0)list=RecommendationPolicy.browse(list,"deals".equals(goal()),preferredTags(),appPrefs().getInt("browse_preference",0));
        if(list.isEmpty())p.addView(caption(live()?"沒有符合篩選的商品。試試其它分類。":"目前尚無商品資料。"));else pageGrid(p,s,list,live()?"看完所有符合的商品了。":"看完所有符合的範例商品了。");
        return s;
    }
    private void categoryRail(LinearLayout p){
        HorizontalScrollView h=new HorizontalScrollView(this);h.setHorizontalScrollBarEnabled(false);LinearLayout rail=row();h.addView(rail);
        for(int i=0;i<visibleCategories().length;i++){int cat=i;TextView chip=action(visibleCategories()[i],screen.cat==i?palette.yellow:palette.card,()->{
            if(screen.cat==cat)return; screen.cat=cat;screen.shown=0;hideKeyboard();renderHere();
        });rail.addView(chip);hspace(rail,6);if(i==screen.cat&&i>0)chip.post(()->h.smoothScrollTo(Math.max(0,chip.getLeft()-dp(12)),0));}addWithMargin(p,h,0,10);
    }
    private void filter(){
        LinearLayout form=vertical();form.setPadding(dp(20),dp(6),dp(20),dp(2));form.addView(caption("商品分類"));Spinner cat=spinner(visibleCategories(),screen.cat);form.addView(cat);
        addWithMargin(form,caption("排序方式"),10,0);Spinner sort=spinner(Catalog.SORTS,screen.sort);form.addView(sort);
        CheckBox low=new CheckBox(this);low.setText(live()?"只看目前等於近 30 天最低價":"只看近 30 天最低價");low.setChecked(screen.lowOnly);form.addView(low);
        new AlertDialog.Builder(this).setTitle("篩選與排序").setView(form).setNegativeButton("取消",null)
            .setNeutralButton("重設",(d,w)->{screen.cat=0;screen.sort=0;screen.lowOnly=false;screen.shown=0;renderHere();})
            .setPositiveButton("套用",(d,w)->{screen.cat=cat.getSelectedItemPosition();screen.sort=sort.getSelectedItemPosition();screen.lowOnly=low.isChecked();screen.shown=0;renderHere();}).show();
    }
    private Spinner spinner(String[] values,int selected){Spinner s=new Spinner(this);ArrayAdapter<String> ad=new ArrayAdapter<>(this,android.R.layout.simple_spinner_item,values);ad.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);s.setAdapter(ad);s.setSelection(selected);s.setMinimumHeight(dp(48));return s;}
    private void openProduct(Catalog.Product p){
        if (visibleProduct(p.id)==null)return;
        if(SEARCH.equals(screen.kind)&&!visibleSelection(screen.query,screen.cat,screen.sort,screen.lowOnly).isEmpty())remember(screen.query);
        priceWatches.seen(p);
        if(Catalog.usingRemote())footprints.seenProduct(p.id);
        Screen next=new Screen(DETAIL);next.id=p.id;open(next);
    }
    private LinearLayout illustration(Catalog.Product p,int iconSize){
        LinearLayout tile=row();tile.setGravity(Gravity.CENTER);tile.setBackground(shape(p.icon==R.drawable.smk_compact||p.icon==R.drawable.smk_shirt?palette.peach:palette.cream,0,12));
        if(p.imageUrl!=null){
            ImageView photo=new ImageView(this);photo.setScaleType(ImageView.ScaleType.CENTER_INSIDE);photo.setImageResource(p.icon);
            photo.setContentDescription(p.name);tile.setClipToOutline(true);
            NetImage.load(this,p.imageUrl,photo);
            tile.addView(photo,new LinearLayout.LayoutParams(-1,-1));return tile;
        }
        tile.addView(icon(p.icon,palette.ink),new LinearLayout.LayoutParams(dp(iconSize),dp(iconSize)));return tile;
    }
    private View gridCell(Catalog.Product product){
        LinearLayout card=hard(palette.card,8);
        card.addView(illustration(product,32),new LinearLayout.LayoutParams(-1,dp(62)));
        TextView name=heading(product.name,14);name.setMinLines(2);name.setMaxLines(3);name.setEllipsize(android.text.TextUtils.TruncateAt.END);addWithMargin(card,name,5,4);
        card.addView(label(money(product.price)+" "+priceWord(),14,palette.accent,Typeface.BOLD));
        card.setContentDescription(product.name+"，"+priceWord()+" "+money(product.price));card.setOnClickListener(v->openProduct(product));return card;
    }
    private static final int PAGE_SIZE=8;
    private void pageGrid(LinearLayout parent,ScrollView scroll,List<Catalog.Product> products,String end){
        Screen owner=screen;LinearLayout grid=vertical();parent.addView(grid);
        TextView footer=caption("");footer.setGravity(Gravity.CENTER);addWithMargin(parent,footer,4,5);
        final int[] index={0};
        java.util.function.IntConsumer append=n->{int target=Math.min(n,products.size());
            while(index[0]<target){LinearLayout r=row();r.setBaselineAligned(false);weight(r,gridCell(products.get(index[0]++)));hspace(r,8);
                if(index[0]<target)weight(r,gridCell(products.get(index[0]++)));else weight(r,new View(this));addWithMargin(grid,r,0,8);
            }
            owner.shown=index[0];footer.setText(index[0]<products.size()?(live()?"往下滑，載入下一批商品":"往下滑，載入下一批範例商品"):end);
        };
        append.accept(Math.max(PAGE_SIZE,owner.shown));
        Runnable more=()->{if(screen!=owner||grid.getParent()==null||!grid.isAttachedToWindow()||index[0]>=products.size())return;
            if(scroll.getChildCount()>0 && scroll.getChildAt(0).getBottom()-(scroll.getScrollY()+scroll.getHeight())<dp(176))append.accept(index[0]+PAGE_SIZE);
        };
        scroll.setOnScrollChangeListener((v,x,y,ox,oy)->more.run());scroll.post(more);
    }
    private void openSearch(){
        if(SEARCH.equals(screen.kind)){focusSearch();return;}Screen next=new Screen(SEARCH);next.focus=true;open(next);
    }
    private void focusSearch(){
        EditText field=activeSearch;if(field==null)return;field.requestFocus();field.postDelayed(()->{
            if(field==activeSearch&&field.hasFocus())((InputMethodManager)getSystemService(INPUT_METHOD_SERVICE)).showSoftInput(field,InputMethodManager.SHOW_IMPLICIT);
        },170);
    }
    private View buildSearch(){
        ScrollView s=page();LinearLayout p=column(s);
        FrameLayout perch=new FrameLayout(this);
        PiggyScene searchPig=new PiggyScene(this,PiggyScene.Pose.PERCH,screen.query.isEmpty());
        perch.addView(searchPig,new FrameLayout.LayoutParams(dp(72),dp(52),Gravity.END));
        searchPig.setVisibility(screen.query.trim().isEmpty()?View.VISIBLE:View.INVISIBLE);
        p.addView(perch,new LinearLayout.LayoutParams(-1,dp(52)));
        EditText input=new EditText(this);activeSearch=input;input.setSingleLine(true);input.setTextSize(16);input.setTextColor(palette.ink);input.setHintTextColor(palette.muted);input.setHint("搜尋商品、品牌或分類");
        input.setPadding(dp(13),dp(10),dp(13),dp(10));input.setMinHeight(dp(50));input.setBackground(shape(palette.card,palette.accent,14));input.setInputType(InputType.TYPE_CLASS_TEXT);input.setImeOptions(EditorInfo.IME_ACTION_SEARCH|EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        input.setFilters(new InputFilter[]{new InputFilter.LengthFilter(70)});input.setText(screen.query);input.setSelection(input.length());
        LinearLayout field=row();weight(field,input);hspace(field,6);TextView clear=action("清空",palette.card,()->{input.setText("");focusSearch();});field.addView(clear);clear.setVisibility(input.length()>0?View.VISIBLE:View.GONE);addWithMargin(p,field,0,9);
        addWithMargin(p,banner(live()?"搜尋已同步的酷澎商品目錄（每小時更新）。":"目前尚未取得商品目錄，連網同步後即可搜尋。"),0,12);
        LinearLayout result=vertical();p.addView(result);
        Runnable refresh=()->{clear.setVisibility(input.length()>0?View.VISIBLE:View.GONE);searchResults(result,s,input);};refresh.run();
        input.addTextChangedListener(new TextWatcher(){public void beforeTextChanged(CharSequence t,int a,int c,int f){}public void onTextChanged(CharSequence t,int a,int b,int c){screen.query=t.toString();searchPig.setVisibility(screen.query.trim().isEmpty()?View.VISIBLE:View.INVISIBLE);screen.shown=0;refresh.run();}public void afterTextChanged(Editable e){}});
        input.setOnEditorActionListener((v,a,event)->{if(a==EditorInfo.IME_ACTION_SEARCH||event!=null){remember(input.getText().toString());hideKeyboard();return true;}return false;});
        if(screen.focus){screen.focus=false;input.post(this::focusSearch);}else{p.setFocusableInTouchMode(true);p.requestFocus();}
        return s;
    }
    private void searchResults(LinearLayout out,ScrollView s,EditText field){
        out.removeAllViews();String q=screen.query.trim();
        if(q.isEmpty()){
            section(out,"最近搜尋",recentSearch.isEmpty()?null:"清除",palette.card,recentSearch.isEmpty()?null:()->{recentSearch.clear();appPrefs().edit().remove("recent").apply();searchResults(out,s,field);});
            if(recentSearch.isEmpty())addWithMargin(out,caption("沒有最近搜尋。搜尋紀錄只存在這支手機。"),0,9);
            else{LinearLayout c=hard(palette.card,9);for(String term:recentSearch){if(!LocalAgeGate.allowsRestricted(this)&&LocalAgeGate.restrictedText(term))continue;TextView t=action(term,palette.card,()->submitKeyword(field,term));addWithMargin(c,t,0,5);}addWithMargin(out,c,0,8);}
            section(out,live()?"推薦關鍵字":"推薦關鍵字",null,palette.card,null);HorizontalScrollView rail=new HorizontalScrollView(this);rail.setHorizontalScrollBarEnabled(false);LinearLayout r=row();rail.addView(r);
            for(String k:Catalog.SUGGESTIONS){r.addView(action(k,r.getChildCount()==0?palette.yellow:palette.card,()->submitKeyword(field,k)));hspace(r,6);}addWithMargin(out,rail,0,8);
        }else{
            section(out,"搜尋結果","篩選與排序",palette.card,this::filter);
            if(screen.cat!=0||screen.sort!=0||screen.lowOnly)addWithMargin(out,caption(visibleCategories()[screen.cat]+" · "+Catalog.SORTS[screen.sort]+(screen.lowOnly?" · 近 30 天最低":"")),0,5);
            List<Catalog.Product> products=visibleSelection(q,screen.cat,screen.sort,screen.lowOnly);
            if(!products.isEmpty()){addWithMargin(out,caption(products.size()+(live()?" 件商品":" 件範例商品")),0,9);pageGrid(out,s,products,live()?"已顯示所有符合的商品。":"已顯示所有符合的範例商品。");return;}
            LinearLayout empty=hard(palette.peach,13);empty.addView(heading("找不到符合的商品",17));addWithMargin(empty,caption("請試試另一個關鍵字，或調整篩選條件。"),4,1);addWithMargin(out,empty,0,12);
        }
        section(out,live()?"推薦商品":"推薦商品",null,palette.card,null);pageGrid(out,s,visibleRecommendations(null,goal()),live()?"推薦已看完，沒有重複商品。":"範例推薦已看完，沒有重複商品。");
    }
    private void submitKeyword(EditText field,String q){field.setText(q);field.setSelection(field.length());remember(q);hideKeyboard();}
    private View buildDetail(){
        ScrollView s=page();LinearLayout p=column(s);Catalog.Product product=visibleProduct(screen.id);if(product==null)return s;
        LinearLayout hero=illustration(product,67);hero.setBackground(hardBg(product.icon==R.drawable.smk_compact?palette.peach:palette.cream,16));p.addView(hero,new LinearLayout.LayoutParams(-1,dp(132)));
        addWithMargin(p,heading(product.name,25),10,6);
        addWithMargin(p,banner((live()?"酷澎商品 · ":"商品示意 · ")+product.category+(product.price==product.low()?(live()?" · 近 30 天最低":" · 樣本最低"):"")+(product.limited?(live()?" · 目前最低價":" · 限時示意"):"")),0,11);
        LinearLayout price=hard(palette.card,14);price.addView(caption(live()?"酷澎目前價格":"範例價格"));price.addView(label(money(product.price),31,palette.accent,Typeface.BOLD));
        addWithMargin(price,caption(live()?"近 30 天最低 "+money(product.low())+" · 近 30 天高點 "+money(product.average):"樣本最低 "+money(product.low())+" · 範例均價 "+money(product.average)),4,0);
        addWithMargin(price,caption("上次查價："+checkedAt(product)),3,0);addWithMargin(p,price,0,10);
        LinearLayout checkout=row();checkout.setBaselineAligned(false);
        weight(checkout,action("加入購物車",palette.yellow,()->{int n=cart.getOrDefault(product.id,0);if(n>=99){toast("這件商品已達 99 件上限");return;}setCart(product,n+1);toast(live()?"已加入購物車":"已加入範例購物車");}));hspace(checkout,6);
        TextView purchase;
        if(product.link!=null){purchase=action("前往購買",palette.yellow,()->openLink(product));purchase.setContentDescription("前往購買，開啟酷澎");}
        else{purchase=action("購買",palette.cream,null);purchase.setEnabled(false);purchase.setTextColor(palette.muted);purchase.setContentDescription("購買，範例商品尚未開放");}
        weight(checkout,purchase);
        if(product.shareUrl()!=null){hspace(checkout,6);weight(checkout,action("分享好康",palette.card,()->shareProductLink(product)));}
        addWithMargin(p,checkout,0,4);addWithMargin(p,caption(product.link!=null?"實際價格與庫存以酷澎結帳頁為準。":"尚無實際購買連結，購買按鈕暫不開放。"),0,11);
        if(live()){
            boolean watching=priceWatches.watching(product.id);
            TextView watch=action(watching?"價格變動會通知你":"價格變動提醒",watching?palette.yellow:palette.card,()->{
                priceWatches.toggle(product);if(priceWatches.watching(product.id))askPriceNotificationPermission();renderHere();
            });
            watch.setSelected(watching);
            addWithMargin(p,watch,0,7);
            addWithMargin(p,caption("開啟後，這個商品變動就發本機通知，不用設定目標價。"),0,11);
        }else if(Sync.isTest())addWithMargin(p,targetCard(product),0,11);
        LinearLayout graph=hard(palette.card,14);graph.addView(heading(live()?"價格走勢 · 近 30 天":"價格走勢 · 範例",17));TextView order=caption("從舊到新");order.setGravity(Gravity.END);graph.addView(order);
        View plot=new PriceChart(product);graph.addView(plot,new LinearLayout.LayoutParams(-1,dp(105)));graph.addView(caption(live()?"酷澎每小時紀錄的實際價格；資料時間較短時點會比較少。":"這些是範例數字，不代表近 30 天實價或特價。"));addWithMargin(p,graph,0,11);
        section(p,live()?"你可能也會喜歡":"你可能也會喜歡 · 範例",null,palette.card,null);pageGrid(p,s,visibleRecommendations(product,goal()),live()?"推薦已看完，沒有重複商品。":"範例推薦已看完，沒有重複商品。");return s;
    }
    private final class PriceChart extends View {
        final Catalog.Product product;final Paint a=new Paint(Paint.ANTI_ALIAS_FLAG);
        PriceChart(Catalog.Product p){super(MainActivity.this);product=p;StringBuilder d=new StringBuilder(live()?"近 30 天價格走勢，從舊到新：":"範例價格走勢，從舊到新：");for(int v:p.history)d.append(' ').append(v).append(" 元");setContentDescription(d);setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);}
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);float pad=dp(10), width=getWidth()-2*pad,h=getHeight()-2*pad;if(width<=0||h<=0)return;
            int min=product.low(),max=java.util.Arrays.stream(product.history).max().orElse(min);
            a.setColor(palette.border);a.setStyle(Paint.Style.STROKE);a.setStrokeWidth(dp(1));for(int i=0;i<=2;i++){float y=pad+h*i/2;c.drawLine(pad,y,pad+width,y,a);}
            Path path=new Path();int[] values=product.history;float[] ys=new float[values.length];
            for(int i=0;i<values.length;i++){float x=pad+(values.length>1?width*i/(values.length-1):width/2),y=pad+h*(max-values[i])/Math.max(1,max-min);ys[i]=y;if(i==0)path.moveTo(x,y);else path.lineTo(x,y);}
            a.setColor(palette.accent);a.setStrokeWidth(dp(2));c.drawPath(path,a);a.setStyle(Paint.Style.FILL);
            for(int i=0;i<values.length;i++){float x=pad+(values.length>1?width*i/(values.length-1):width/2);a.setColor(palette.ink);c.drawCircle(x,ys[i],dp(4),a);a.setColor(palette.yellow);c.drawCircle(x,ys[i],dp(2.5f),a);}
        }
    }
    private View buildCart(){
        ScrollView s=page();LinearLayout p=column(s);
        addWithMargin(p,banner(live()?"購物車只存本機，金額是酷澎同步價，不會向商家下單。":"購物車只存本機，金額為範例，不會向商家下單。"),0,12);
        if(cart.isEmpty()){
            LinearLayout empty=hard(palette.card,17);empty.addView(heading("購物車是空的",21));addWithMargin(empty,caption(live()?"到商品詳情就能把商品加進來。":"到商品詳情就能把範例商品加進來。"),3,10);empty.addView(action("逛好康",palette.yellow,()->showTab(1)));p.addView(empty);addCartPriceNotice(p);return s;
        }
        boolean hasVisible=false;for(String key:cart.keySet())if(visibleProduct(key)!=null){hasVisible=true;break;}
        if(hasVisible)addWithMargin(p,caption("左滑商品可以移除。"),0,8);
        else addWithMargin(p,caption("目前沒有可顯示的商品；原購物車資料仍保留在這支手機。"),0,8);
        long subtotal=0;
        for(String key:new ArrayList<>(cart.keySet())){
            Catalog.Product pr=visibleProduct(key);if(pr==null)continue;int qty=cart.get(key);subtotal+=(long)pr.price*qty;
            LinearLayout line=hard(palette.card,12), item=row();item.addView(illustration(pr,26),new LinearLayout.LayoutParams(dp(49),dp(52)));hspace(item,10);
            LinearLayout description=vertical();description.addView(heading(pr.name,16));description.addView(label(money(pr.price)+(live()?" 酷澎單價":" 範例單價"),13,palette.accent,Typeface.BOLD));weight(item,description);item.setOnClickListener(v->openProduct(pr));line.addView(item);
            LinearLayout ctr=row();TextView minus=action("−",palette.card,()->{setCart(pr,qty-1);renderHere();});minus.setEnabled(qty>1);minus.setAlpha(qty>1?1f:.45f);minus.setContentDescription("減少 "+pr.name+" 數量");ctr.addView(minus,new LinearLayout.LayoutParams(dp(48),-2));
            TextView number=heading(Integer.toString(qty),16);number.setGravity(Gravity.CENTER);number.setContentDescription("數量 "+qty);ctr.addView(number,new LinearLayout.LayoutParams(dp(46),-2));
            TextView plus=action("＋",palette.card,()->{setCart(pr,qty+1);renderHere();});plus.setEnabled(qty<99);plus.setAlpha(qty<99?1f:.45f);plus.setContentDescription("增加 "+pr.name+" 數量");ctr.addView(plus,new LinearLayout.LayoutParams(dp(48),-2));
            weight(ctr,new View(this));TextView remove=action("移除",palette.cream,()->{setCart(pr,0);renderHere();});remove.setContentDescription("移除 "+pr.name);ctr.addView(remove);addWithMargin(line,ctr,8,0);
            if(Sync.isTest()&&!live()){int cash=target(pr);addWithMargin(line,action(cash>0?"目標價 "+money(cash)+" · 試設":"設定目標價 · 試設",palette.card,()->editTarget(pr)),6,0);}
            TextView swipe=heading("移除",15);swipe.setTextColor(0xFFFFFFFF);swipe.setGravity(Gravity.END|Gravity.CENTER_VERTICAL);
            swipe.setPadding(dp(12),0,dp(20),0);swipe.setBackground(shape(palette.accent,palette.accent,14));
            addWithMargin(p,new SwipeRemoveRow(this,swipe,line,()->{setCart(pr,0);renderHere();}),0,9);
        }
        if(hasVisible){
            LinearLayout t=hard(palette.peach,14);t.addView(heading(live()?"小計":"範例小計",17));t.addView(label(money(subtotal),29,palette.accent,Typeface.BOLD));
            t.addView(caption(live()?"按同步價格與數量估算，並非結帳金額。購買時請在商品詳情點「前往購買」。":"範例金額不代表實際售價或結帳金額。"));addWithMargin(p,t,2,10);
        }
        addCartPriceNotice(p);return s;
    }
    private void addCartPriceNotice(LinearLayout list){
        LinearLayout notice=hard(palette.card,14);notice.addView(heading("降價通知",16));
        addWithMargin(notice,caption("購物車和逛過的商品降價時，可由這支手機發送通知。可在「設定」關閉。"),4,0);
        addWithMargin(list,notice,2,14);
    }
    private void shareProductLink(Catalog.Product product) {
        if(visibleProduct(product.id)==null)return;
        String link = product.shareUrl();
        if (link == null) return;
        Intent send = new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, link);
        try { startActivity(Intent.createChooser(send, "分享好康")); }
        catch (android.content.ActivityNotFoundException ignored) { toast("目前無法開啟分享"); }
    }

    private SiteEvents offers() {
        if (siteEvents == null) { siteEvents = new SiteEvents(this); siteEvents.load(); }
        return siteEvents;
    }
    private void refreshOffers(boolean force) {
        offers().refresh(force, () -> {
            if (!isFinishing() && !isDestroyed() && (HOME.equals(screen.kind) || TOPIC.equals(screen.kind) && screen.cat == Catalog.CALENDAR_TOPIC)) renderHere();
        });
    }
    private View buildOfferCalendar() {
        ScrollView scroll=page(); LinearLayout column=column(scroll); SiteEvents store=offers();
        android.view.ViewGroup.LayoutParams full = new LinearLayout.LayoutParams(-1,-2);
        // Week starts on Sunday, like the iOS view. Event dates are Taiwanese calendar dates.
        java.time.LocalDate today = java.time.LocalDate.now(SiteEvents.TAIPEI);
        java.time.YearMonth month = java.time.YearMonth.from(today).plusMonths(screen.offerMonth);
        LinearLayout header=row(); header.setGravity(Gravity.CENTER_VERTICAL);
        View backward=action("‹",palette.card,()->{screen.offerMonth--;screen.offerDay=0;renderHere();});
        backward.setContentDescription("上個月"); header.addView(backward,new LinearLayout.LayoutParams(dp(48),dp(44)));
        TextView heading=heading(month.getYear()+"年"+month.getMonthValue()+"月",18);
        heading.setGravity(Gravity.CENTER);weight(header,heading);
        View forward=action("›",palette.card,()->{screen.offerMonth++;screen.offerDay=0;renderHere();});
        forward.setContentDescription("下個月"); header.addView(forward,new LinearLayout.LayoutParams(dp(48),dp(44)));
        column.addView(header,full);
        if (!store.failed()) refreshOffers(false);
        if (store.fetching() && !store.ready()) addWithMargin(column,caption("正在同步網站的優惠檔期…"),9,7);
        if (store.failed()) {
            addWithMargin(column,caption(store.ready()?"無法更新，顯示上次同步的優惠。":"連不上優惠資料。"),9,6);
            addWithMargin(column,action("重試",palette.card,()->{refreshOffers(true);renderHere();}),0,7);
        }
        int[] counts = new int[32];
        for (SiteEvents.Offer offer:visibleOffers(store)) if (offer.date!=null && java.time.YearMonth.from(offer.date).equals(month)) counts[offer.date.getDayOfMonth()]++;
        LinearLayout days=row();
        for (String day: new String[]{"日","一","二","三","四","五","六"}) {
            TextView title=caption(day);title.setGravity(Gravity.CENTER);weight(days,title);
        }
        addWithMargin(column,days,11,5);
        int start=month.atDay(1).getDayOfWeek().getValue()%7;
        for (int index=0; index<start+month.lengthOfMonth(); index+=7) {
            LinearLayout week=row();
            for(int c=0;c<7;c++) {
                int date=index+c-start+1;
                if(date<1||date>month.lengthOfMonth()){week.addView(new View(this),new LinearLayout.LayoutParams(0,dp(44),1));continue;}
                int count=counts[date];
                int fill=screen.offerDay==date?palette.yellow:count==0?palette.bg:count==1?palette.peach:count<=3?0xFFF0B6AC:0xFFE49A8E;
                TextView cell=label(String.valueOf(date),14,palette.ink,Typeface.NORMAL);
                cell.setGravity(Gravity.CENTER);cell.setBackground(shape(fill,0,8));
                cell.setContentDescription(count==0?date+" 日":date+" 日，有 "+count+" 個優惠活動");
                cell.setSelected(screen.offerDay==date);cell.setOnClickListener(v->{screen.offerDay=date;renderHere();});
                LinearLayout.LayoutParams position=new LinearLayout.LayoutParams(0,dp(44),1);
                position.setMargins(dp(1),dp(1),dp(1),dp(1));week.addView(cell,position);
            }
            column.addView(week);
        }
        addWithMargin(column,caption("底色越深表示當天優惠越多。日期是網站的活動標示，不一定是結束日。"),10,12);
        if (screen.offerDay>0) {
            int day=screen.offerDay;
            addWithMargin(column,heading(day+" 日的優惠",17),0,8);
            if (!store.ready()) addWithMargin(column,caption("尚未取得網站優惠，請稍後再試。"),0,8);
            else if(counts[day]==0) addWithMargin(column,caption("這天沒有優惠活動。"),0,8);
            else for(SiteEvents.Offer offer:visibleOffers(store)) if(month.atDay(day).equals(offer.date)) offerRow(column,offer);
        } else addWithMargin(column,caption("點一個日期看當天的優惠。"),0,10);
        int upcoming=0;
        for (SiteEvents.Offer offer:visibleOffers(store)) {
            if (offer.date != null && offer.date.isBefore(today)) continue;
            if (upcoming==0) addWithMargin(column,heading("近期檔期",17),4,8);
            offerRow(column,offer); if (++upcoming==8) break;
        }
        if (store.ready() && visibleOffers(store).isEmpty()) addWithMargin(column,caption("網站目前還沒有公布優惠檔期。"),0,10);
        return scroll;
    }
    private void offerRow(LinearLayout column, SiteEvents.Offer offer) {
        LinearLayout card=hard(palette.card,12);
        card.addView(label(offer.badge,12,palette.accent,Typeface.BOLD));
        TextView title=heading(offer.title,15);title.setMaxLines(2);title.setEllipsize(android.text.TextUtils.TruncateAt.END);
        addWithMargin(card,title,3,3);
        if (!offer.label.isEmpty()) card.addView(caption(offer.label));
        card.setMinimumHeight(dp(52));card.setOnClickListener(v->{footprints.seenEvent(offer.id,offer.title);Screen next=new Screen(OFFER);next.id=offer.id;open(next);});
        addWithMargin(column,card,0,9);
    }
    private View buildOfferDetail() {
        ScrollView scroll=page();LinearLayout column=column(scroll);SiteEvents.Offer offer=visibleOffer(screen.id);
        if (offer==null) { addWithMargin(column,caption("目前讀不到這則優惠。請回到日曆重新同步。"),8,10);return scroll; }
        addWithMargin(column,label(offer.badge,13,palette.accent,Typeface.BOLD),0,8);
        addWithMargin(column,heading(offer.title,24),0,9);
        if (!offer.label.isEmpty()) addWithMargin(column,caption(offer.label),0,8);
        if (!offer.summary.isEmpty() && !offer.summary.equals(offer.title)) addWithMargin(column,banner(offer.summary),0,11);
        // Public HTML is shown as text only: no WebView, remote scripts, images or clickable injected spans.
        String raw=android.text.Html.fromHtml(offer.content.replace("\n","<br>"),android.text.Html.FROM_HTML_MODE_LEGACY).toString();
        StringBuilder body=new StringBuilder();
        for(String part:raw.split("\\R")) {
            String line=part.trim(); if(line.isEmpty()||line.startsWith("來源"))continue;
            if(body.length()>0)body.append('\n');body.append(line);
        }
        if(body.length()>0){LinearLayout card=hard(palette.card,14);card.addView(caption(body.toString()));addWithMargin(column,card,0,12);}
        String link=offer.sourceFrom(raw);
        if(link!=null) addWithMargin(column,action("查看原始公告",palette.yellow,()->{
            try { startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(link))); }
            catch(android.content.ActivityNotFoundException ignored){toast("目前無法開啟來源網頁");}
        }),0,9);
        return scroll;
    }
    private View buildTopic() {
        ScrollView sc=page(); LinearLayout column=column(sc);
        int type=screen.cat;
        addWithMargin(column,banner("商品與價格由本站同步，實際以酷澎頁面為準。"),0,11);
        if (!live()) {
            addWithMargin(column,caption("尚未取得網站商品資料。"),0,10);
            if(!Sync.isTest())addWithMargin(column,action("重新同步",palette.card,()->Sync.now(this,ok->{if(!isFinishing()&&!isDestroyed()){onRemoteUpdated();renderHere();}})),0,8);
            return sc;
        }
        List<Catalog.Product> products=new ArrayList<>(visibleProducts());
        if (type==0) {
            addWithMargin(column,heading("選一個活動",18),0,8);
            java.util.LinkedHashMap<String,Integer> counts=new java.util.LinkedHashMap<>();
            for(Catalog.Product p:products)counts.put(p.category,counts.getOrDefault(p.category,0)+1);
            List<String> categories=new ArrayList<>(counts.keySet());
            categories.sort(java.util.Comparator.<String>comparingInt(counts::get).reversed().thenComparing(java.util.Comparator.naturalOrder()));
            for(int i=0;i<categories.size();i+=2){
                LinearLayout line=row();
                for(int c=i;c<Math.min(i+2,categories.size());c++){
                    String name=categories.get(c);
                    TextView chip=action(name,name.equals(screen.query)?palette.yellow:palette.card,()->{
                        screen.query=name.equals(screen.query)?"":name; screen.shown=0;renderHere();
                    });
                    chip.setSelected(name.equals(screen.query)); weight(line,chip); if(c==i)hspace(line,8);
                }
                addWithMargin(column,line,0,6);
            }
            if(screen.query.isEmpty())return sc;
            products.removeIf(p->!screen.query.equals(p.category));
        } else if(type==1) {
            products.removeIf(p->p.discount()==0); products.sort(java.util.Comparator.comparingInt(Catalog.Product::discount).reversed());
        } else if(type==2) {
            products.removeIf(p->!p.limited); products.sort(java.util.Comparator.comparingInt(p->p.price));
        } else if(type==4) {
            products.removeIf(p->!p.newItem); products.sort(java.util.Comparator.comparing((Catalog.Product p)->p.checkedAt).reversed());
        }
        addWithMargin(column,caption(products.size()+" 項商品"),4,9);
        if(products.isEmpty()) addWithMargin(column,caption("目前沒有符合這個活動的商品。"),0,8);
        else pageGrid(column,sc,products,"已顯示所有商品。");
        return sc;
    }
    private void saveForm(Screen route){
        if(!ADD.equals(route.kind)||amountInput==null)return;
        route.draftAmount=amountInput.getText().toString();route.draftNote=noteInput.getText().toString();route.draftCategory=selectedCat;route.draftSubcategory=selectedSubcategory;route.draftDate=entryDate.getTimeInMillis();route.draftPreciseTime=preciseEntryTime;
    }
    private void restoreForm(Screen route){
        if(route.draftAmount==null)return;
        amountInput.setText(route.draftAmount);noteInput.setText(route.draftNote);selectedCat=route.draftCategory;selectedSubcategory=route.draftSubcategory;entryDate.setTimeInMillis(route.draftDate);preciseEntryTime=route.draftPreciseTime;updateDateBtn();updateSubcategory();for(TextView chip:chipViews)styleChip(chip,chip.getTag().equals(selectedCat));
    }
    @Override protected void onSaveInstanceState(Bundle out){
        super.onSaveInstanceState(out);
        if(renderedScroll!=null)screen.scroll=renderedScroll.getScrollY();
        saveForm(screen);
        if(preferenceBudgetField!=null)screen.prefBudget=preferenceBudgetField.getText().toString();
        ArrayList<Bundle> encoded=new ArrayList<>();for(Screen v:stack)encoded.add(pack(v));encoded.add(pack(screen));out.putParcelableArrayList("routes",encoded);out.putInt("tab",currentTab);out.putBoolean("defer",widgetDeferredOnboarding);
    }
    private Bundle pack(Screen s){Bundle b=new Bundle();b.putString("kind",s.kind);b.putString("id",s.id);b.putString("query",s.query);b.putInt("cat",s.cat);b.putInt("sort",s.sort);b.putInt("scroll",s.scroll);b.putInt("shown",s.shown);b.putInt("offerMonth",s.offerMonth);b.putInt("offerDay",s.offerDay);b.putString("area",s.area.name());b.putInt("reviewIndex",s.reviewIndex);b.putInt("statsOffset",s.statsOffset);b.putInt("statsPeriod",s.statsPeriod.ordinal());b.putLong("expense",s.expenseId);b.putBoolean("low",s.lowOnly);b.putString("draftA",s.draftAmount);b.putString("draftN",s.draftNote);b.putString("draftC",s.draftCategory);b.putString("draftS",s.draftSubcategory);b.putLong("draftD",s.draftDate);b.putBoolean("draftT",s.draftPreciseTime);b.putInt("prefStep",s.prefStep);b.putStringArrayList("prefTags",new ArrayList<>(s.prefTags));b.putInt("prefTopic",s.prefTopic);b.putInt("prefSort",s.prefSort);b.putString("prefQuick",s.prefQuick);b.putInt("tourIndex",s.tourIndex);b.putString("prefGoal",s.prefGoal);b.putString("prefBudget",s.prefBudget);b.putString("qa",s.quickAmount);b.putString("qs",s.quickSaved);return b;}
    private Screen unpack(Bundle b){Screen s=new Screen(b.getString("kind",HOME));s.id=b.getString("id","");s.query=b.getString("query","");s.cat=b.getInt("cat");s.sort=b.getInt("sort");s.scroll=b.getInt("scroll");s.shown=b.getInt("shown");s.offerMonth=b.getInt("offerMonth");s.offerDay=b.getInt("offerDay");try{s.area=SettingsArea.valueOf(b.getString("area","DATA"));}catch(IllegalArgumentException ignored){}s.reviewIndex=b.getInt("reviewIndex");s.statsOffset=Math.min(0,b.getInt("statsOffset"));s.statsPeriod=LedgerStats.Period.values()[Math.max(0,Math.min(2,b.getInt("statsPeriod",1)))];s.expenseId=b.getLong("expense");s.lowOnly=b.getBoolean("low");s.draftAmount=b.getString("draftA");s.draftNote=b.getString("draftN");s.draftCategory=b.getString("draftC");s.draftSubcategory=b.getString("draftS");s.draftDate=b.getLong("draftD");s.draftPreciseTime=b.getBoolean("draftT");s.prefStep=b.getInt("prefStep");ArrayList<String> tags=b.getStringArrayList("prefTags");if(tags!=null)s.prefTags.addAll(tags);s.prefTopic=b.getInt("prefTopic",-1);s.prefSort=b.getInt("prefSort");s.prefQuick=b.getString("prefQuick","");s.tourIndex=b.getInt("tourIndex");s.prefGoal=b.getString("prefGoal","");s.prefBudget=b.getString("prefBudget","");s.quickAmount=b.getString("qa","");s.quickSaved=b.getString("qs");return s;}
    @SuppressWarnings("deprecation") private void restoreUi(Bundle state){
        currentTab=state.getInt("tab",0);widgetDeferredOnboarding=state.getBoolean("defer");
        ArrayList<Bundle> a=state.getParcelableArrayList("routes");if(a!=null&&!a.isEmpty()){for(int i=0;i<a.size()-1;i++)stack.add(unpack(a.get(i)));screen=unpack(a.get(a.size()-1));}
        render();
    }
    private static final String NOTICE_CHANNEL="price_demo_local", DROP_CHANNEL="price_drop_local";
    private static final int LEGAL_VERSION=2;
    private static final int NOTICE_TEST=7013, NOTICE_PERMISSION=7014;
    private SharedPreferences alertPrefs(){return getSharedPreferences("local_target_prices",MODE_PRIVATE);}
    private int target(Catalog.Product p){return alertPrefs().getInt(p.id,0);}
    private View targetCard(Catalog.Product product){
        LinearLayout box=hard(palette.peach,14);
        box.addView(heading(live()?"到價提醒":"到價提醒 · 範例",18));
        int saved=target(product);
        addWithMargin(box,caption(saved>0?"已存目標價 "+money(saved):"直接輸入你想等到的價格。"),2,5);
        addWithMargin(box,caption(live()?"只存本機。價格每小時同步，達標時發本機通知。":"只存本機。尚未接實價，不會追價或自動通知。"),0,9);
        EditText input=targetField(saved);addWithMargin(box,input,0,7);addSuggestion(box,product,input);
        LinearLayout buttons=row();weight(buttons,action("儲存目標價",palette.yellow,()->{
            if(!saveTarget(product,input))return;
            hideKeyboard();renderHere();
        }));
        if(saved>0){hspace(buttons,8);weight(buttons,action("刪除目標",palette.card,()->{alertPrefs().edit().remove(product.id).apply();hideKeyboard();renderHere();}));}
        addWithMargin(box,buttons,9,0);return box;
    }
    private EditText targetField(int old){
        EditText e=new EditText(this);e.setSingleLine(true);e.setContentDescription("目標價，台幣");e.setHint("輸入目標價（台幣）");e.setInputType(InputType.TYPE_CLASS_NUMBER);
        e.setFilters(new InputFilter[]{new InputFilter.LengthFilter(7)});e.setImeOptions(EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        e.setTextSize(16);e.setTextColor(palette.ink);e.setBackground(shape(palette.card,palette.border,13));e.setMinHeight(dp(50));e.setPadding(dp(12),0,dp(12),0);
        if(old>0)e.setText(Integer.toString(old));
        e.addTextChangedListener(new TextWatcher(){public void beforeTextChanged(CharSequence t,int a,int c,int f){}public void onTextChanged(CharSequence t,int a,int b,int c){}public void afterTextChanged(Editable text){if(e.getError()!=null)e.setError(null);}});
        return e;
    }
    private void addSuggestion(LinearLayout parent,Catalog.Product product,EditText input){
        LinearLayout block=vertical();block.setBackground(shape(palette.card,palette.border,13));block.setPadding(dp(11),dp(9),dp(11),dp(9));
        int suggested=product.suggestedTarget();
        block.addView(heading((live()?"建議價 ":"範例建議價 ")+money(suggested),16));
        String explain=live()?"取近 30 天最低價 "+money(product.low())+" 和目前酷澎價 "+money(product.price)+" 中較低的數字。你也可以自行調整。":"取過去樣本最低價 "+money(product.pastLow())+" 和目前範例價 "+money(product.price)+" 中較低的數字。你也可以自行調整。";
        addWithMargin(block,caption(explain),3,7);
        block.addView(action("帶入建議價",palette.card,()->{input.setText(Integer.toString(suggested));input.setSelection(input.length());}));
        parent.addView(block);
    }
    private boolean saveTarget(Catalog.Product product,EditText input){
        int amount;
        try{amount=Integer.parseInt(input.getText().toString());if(amount<=0||amount>9999999)throw new NumberFormatException();}
        catch(NumberFormatException ex){input.setError("請輸入大於 0 的台幣整數");return false;}
        alertPrefs().edit().putInt(product.id,amount).apply();toast(live()?"已存目標價，達標時會發本機通知":"已存目標價，實價通知尚未啟用");return true;
    }
    private void editTarget(Catalog.Product product){
        ScrollView scroll=page();LinearLayout form=column(scroll);
        addWithMargin(form,caption(live()?"只存本機。同步後達標會發本機通知。":"只存本機。價格尚未串接，設定後不會自動通知。"),0,8);
        int old=target(product);EditText input=targetField(old);addWithMargin(form,input,0,7);addSuggestion(form,product,input);
        AlertDialog.Builder b=new AlertDialog.Builder(this).setTitle(live()?"目標價":"目標價 · 範例").setView(scroll).setNegativeButton("取消",null).setPositiveButton("儲存",null);
        if(old>0)b.setNeutralButton("刪除目標",(d,w)->{alertPrefs().edit().remove(product.id).apply();renderHere();});
        AlertDialog dialog=b.create();dialog.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{if(saveTarget(product,input)){dialog.dismiss();renderHere();}});
    }
    private View buildAlerts(){
        ScrollView s=page();LinearLayout p=column(s);addWithMargin(p,heading("我的目標價",26),0,7);
        addWithMargin(p,banner(live()?"設定只存手機。每次同步價格後檢查一次，達標發本機通知；App 關閉時不會檢查。":"設定只存手機。尚無即時價格資料，不會背景追價或自動發通知。"),0,13);
        int count=0;for(Catalog.Product pr:visibleProducts()){int amount=target(pr);if(amount<=0)continue;count++;
            LinearLayout c=hard(palette.card,12);c.addView(heading(pr.name,16));addWithMargin(c,caption("目標價 "+money(amount)+(live()?" · 目前酷澎價 "+money(pr.price):" · 實價未啟用")),3,8);c.addView(action("編輯目標價",palette.card,()->editTarget(pr)));addWithMargin(p,c,0,8);
        }
        if(count==0)addWithMargin(p,caption(live()?"尚未設定目標價。到商品詳情就能設定。":"尚未設定目標價。到範例商品詳情就能先試設。"),0,13);
        LinearLayout test=hard(palette.cream,14);test.addView(heading("本機通知測試",16));addWithMargin(test,caption("只有按下測試才會發送，不需要網路。手機若詢問通知權限，允許後才看得到。"),4,8);
        test.addView(action("發送一則測試通知",palette.card,this::tryLocalNotification));addWithMargin(p,test,0,7);return s;
    }
    private void maybeAskForPriceNotifications(){
        if(Sync.isTest()||Build.VERSION.SDK_INT<33||!priceWatches.enabled()||!appPrefs().getBoolean("onboarded",false)
            ||appPrefs().getBoolean("price_notification_asked",false))return;
        appPrefs().edit().putBoolean("price_notification_asked",true).apply();
        askPriceNotificationPermission();
    }
    private void askPriceNotificationPermission(){
        if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED)
            requestPermissions(new String[]{android.Manifest.permission.POST_NOTIFICATIONS},3011);
    }
    private void tryLocalNotification(){
        if(Build.VERSION.SDK_INT>=33&&checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=PackageManager.PERMISSION_GRANTED){
            requestPermissions(new String[]{android.Manifest.permission.POST_NOTIFICATIONS},NOTICE_PERMISSION);return;
        }
        postLocalTestNotice();
    }
    private void postLocalTestNotice(){
        NotificationManager n=getSystemService(NotificationManager.class);
        if(n==null||!n.areNotificationsEnabled()){toast("手機通知已關閉，這次沒有送出測試");return;}
        n.createNotificationChannel(new NotificationChannel(NOTICE_CHANNEL,"到價提醒測試",NotificationManager.IMPORTANCE_DEFAULT));
        NotificationChannel c=n.getNotificationChannel(NOTICE_CHANNEL);
        if(c==null||c.getImportance()==NotificationManager.IMPORTANCE_NONE){toast("到價提醒測試的通知類別已關閉");return;}
        Notification sample=new Notification.Builder(this,NOTICE_CHANNEL).setSmallIcon(R.drawable.notification_price)
                .setContentTitle("到價提醒 · 本機測試")
                .setContentText("你剛剛送出的測試，不是真實降價通知。")
                .setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).build();
        try{n.notify(NOTICE_TEST,sample);toast("已送出本機測試通知");}
        catch(SecurityException ex){toast("目前沒有通知權限，這次沒有送出測試");}
    }
    @Override public void onRequestPermissionsResult(int code,String[] perms,int[] result){
        super.onRequestPermissionsResult(code,perms,result);
        if(code==RECEIPT_CAMERA_PERMISSION){
            Screen awaiting=receiptPermissionOwner;receiptPermissionOwner=null;
            if(awaiting==null||awaiting!=screen||!RECEIPT.equals(screen.kind))return;
            if(result.length>0&&result[0]==PackageManager.PERMISSION_GRANTED)showReceiptScanner();
            else{screen.receiptMessage="未開放相機權限，可以從相簿選發票，或到系統設定開啟相機。";renderHere();}
            return;
        }
        if(code==3011){
            if(LedgerReminder.enabled(this)&&result.length>0&&result[0]==PackageManager.PERMISSION_GRANTED)LedgerReminder.update(this,store.all(),true);
            if(screen!=null&&SETTING.equals(screen.kind)&&screen.area==SettingsArea.NOTIFICATIONS)renderHere();return;
        }
        if(code==NOTICE_PERMISSION){if(result.length>0&&result[0]==PackageManager.PERMISSION_GRANTED)postLocalTestNotice();else toast("未允許通知，目標價設定仍保留");}
    }
}
