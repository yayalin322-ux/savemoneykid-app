package com.yayalin.savemoneykid;

enum SettingsArea {
    ACCOUNT("帳號","登入、基本資料、刪除帳號",R.drawable.smk_nav_tools),
    APPEARANCE("外觀與動畫","深色、淺色、隨系統",R.drawable.smk_nav_tools),
    PRIVACY("隱私與安全","生物辨識、App 密碼",R.drawable.smk_guide),
    LEDGER("記帳","常用分類與每月預算",R.drawable.smk_book),
    NOTIFICATIONS("通知","降價與記帳提醒",R.drawable.notification_price),
    RECOMMENDATIONS("首頁與好康偏好","推薦目標、分類與排序",R.drawable.smk_nav_bag),
    DATA("資料","本機資料、隱私政策與條款",R.drawable.smk_book),
    CARRIER("手機載具","條碼與小工具",R.drawable.smk_nav_book),
    SUPPORT("幫助與關於","問題回報、常見問題、版本資訊",R.drawable.smk_guide);
    final String label,detail;final int icon;
    SettingsArea(String label,String detail,int icon){this.label=label;this.detail=detail;this.icon=icon;}
}
