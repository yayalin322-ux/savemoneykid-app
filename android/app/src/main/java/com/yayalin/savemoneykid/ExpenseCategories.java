package com.yayalin.savemoneykid;

import java.util.LinkedHashMap;
import java.util.Map;

/** The category labels are persistent identifiers, matching the iOS ledger. */
final class ExpenseCategories {
    private static final Map<String,String[]> LABELS=new LinkedHashMap<>();
    static {
        LABELS.put("早餐",new String[]{"早餐店","超商","麵包店"});
        LABELS.put("午餐",new String[]{"便當","小吃","餐廳","外送"});
        LABELS.put("晚餐",new String[]{"便當","小吃","餐廳","外送"});
        LABELS.put("飲料",new String[]{"咖啡","手搖飲","超商飲料"});
        LABELS.put("點心",new String[]{"甜點","零食","鹹食"});
        LABELS.put("其他飲食",new String[]{"水果","宵夜","聚餐"});
        LABELS.put("車資",new String[]{"捷運","公車","計程車","加油","停車"});
        LABELS.put("旅遊",new String[]{"住宿","交通","門票","餐飲"});
        LABELS.put("通訊",new String[]{"電信費","網路費"});
        LABELS.put("購物",new String[]{"服飾","3C","美妝","生活雜貨"});
        LABELS.put("日用品",new String[]{"衛生紙品","清潔用品","文具"});
        LABELS.put("居家",new String[]{"房租","水電","家具","修繕"});
        LABELS.put("娛樂",new String[]{"電影","遊戲","串流","KTV"});
        LABELS.put("醫療",new String[]{"門診","藥品","保健品"});
        LABELS.put("教育",new String[]{"書籍","課程","學費"});
        LABELS.put("人情",new String[]{"紅包","禮物","請客"});
        LABELS.put("投資",new String[]{"股票","基金","其他"});
        LABELS.put("其他",new String[]{"其他"});
    }
    static String[] categories(){return LABELS.keySet().toArray(new String[0]);}
    static String[] details(String cat){String[] choices=LABELS.get(cat);return choices==null?new String[0]:choices.clone();}
}
