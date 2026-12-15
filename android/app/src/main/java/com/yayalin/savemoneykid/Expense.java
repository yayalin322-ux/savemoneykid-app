package com.yayalin.savemoneykid;

/** 一筆支出紀錄。 */
public class Expense {
    public long id;
    public String date;      // yyyy-MM-dd
    public double amount;    // 新台幣
    public String cat;       // 分類（見 MainActivity.CATS）
    public String note;      // 備註，可空字串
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
        return o;
    }

    public static Expense fromJson(org.json.JSONObject o) {
        return new Expense(
                o.optLong("id"),
                o.optString("date"),
                o.optDouble("amount"),
                o.optString("cat"),
                o.optString("note"),
                o.optLong("createdAt"));
    }
}
