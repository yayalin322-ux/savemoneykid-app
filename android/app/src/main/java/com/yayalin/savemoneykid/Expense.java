package com.yayalin.savemoneykid;

/** 一筆支出紀錄。 */
public class Expense {
    public long id;
    public String date;      // yyyy-MM-dd
    public double amount;    // 新台幣
    public String cat;       // 分類（見 MainActivity.CATS）
    public String note;      // 備註，可空字串
    String localReceiptId; // optional; never part of a share or at-rest cloud payload
    String subcategory;    // optional; older Android entries are unchanged
    long spentAt;          // selected local date and time; zero means date-only legacy or receipt
    public long createdAt;   // 建立時間戳

    public Expense(long id, String date, double amount, String cat, String note, long createdAt) {
        this.id = id;
        this.date = date;
        this.amount = amount;
        this.cat = cat;
        this.note = note == null ? "" : note;
        this.createdAt = createdAt;
    }

    public org.json.JSONObject toJson() throws org.json.JSONException {
        org.json.JSONObject o = new org.json.JSONObject();
        o.put("id", id);
        o.put("date", date);
        o.put("amount", amount);
        o.put("cat", cat);
        o.put("note", note);
        o.put("createdAt", createdAt);
        if(subcategory!=null)o.put("subcategory",subcategory);
        if(spentAt>0)o.put("spentAt",spentAt);
        if(localReceiptId!=null)o.put("localReceiptId",localReceiptId);
        return o;
    }

    public static Expense fromJson(org.json.JSONObject o) {
        Expense expense=new Expense(
                o.optLong("id"),
                o.optString("date"),
                o.optDouble("amount"),
                o.optString("cat"),
                o.optString("note"),
                o.optLong("createdAt"));
        expense.subcategory=o.optString("subcategory",null);
        expense.spentAt=o.optLong("spentAt",0);
        expense.localReceiptId=o.optString("localReceiptId",null);
        return expense;
    }
}
