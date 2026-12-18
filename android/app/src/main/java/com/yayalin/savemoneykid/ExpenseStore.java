package com.yayalin.savemoneykid;

import org.json.JSONArray;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/**
 * 本機支出儲存：全部紀錄存在手機內部儲存空間的 expenses.json，
 * 不連銀行、不上傳任何伺服器。
 */
public class ExpenseStore {

    private final File file;
    private boolean readable=true;
    private final List<Expense> items = new ArrayList<>();

    public ExpenseStore(File dir) {
        this.file = new File(dir, "expenses.json");
        load();
    }

    private void load() {
        items.clear();
        if (!file.exists()) return;
        try {
            byte[] buf = new byte[(int) file.length()];
            FileInputStream in = new android.util.AtomicFile(file).openRead();
            int off = 0, r;
            while (off < buf.length && (r = in.read(buf, off, buf.length - off)) > 0) off += r;
            in.close();
            JSONArray arr = new JSONArray(new String(buf, StandardCharsets.UTF_8));
            for (int i = 0; i < arr.length(); i++) items.add(Expense.fromJson(arr.getJSONObject(i)));
        } catch (Exception ignored) {
            items.clear();
            readable=false; // Never replace malformed source data with a new ledger.
        }
    }

    private boolean save() {
        if(!readable)return false;
        android.util.AtomicFile atomic=new android.util.AtomicFile(file);
        FileOutputStream out=null;
        try {
            JSONArray arr=new JSONArray();for(Expense e:items)arr.put(e.toJson());
            out=atomic.startWrite();out.write(arr.toString().getBytes(StandardCharsets.UTF_8));atomic.finishWrite(out);return true;
        }catch(Exception ignored){if(out!=null)atomic.failWrite(out);return false;}
    }
    public synchronized void add(Expense e) { put(e); }
    public synchronized boolean put(Expense e){
        for(int i=0;i<items.size();i++)if(items.get(i).id==e.id){Expense old=items.set(i,e);if(save())return true;items.set(i,old);return false;}
        items.add(e);if(save())return true;items.remove(items.size()-1);return false;
    }
    synchronized boolean addNew(Expense e){
        java.util.Set<Long> used=new java.util.HashSet<>();for(Expense item:items)used.add(item.id);
        while(used.contains(e.id))e.id++;
        return put(e);
    }
    public synchronized boolean remove(long id) {
        for(int i=0;i<items.size();i++)if(items.get(i).id==id){Expense old=items.remove(i);if(save())return true;items.add(i,old);return false;}return false;
    }

    enum Post { SAVED, DUPLICATE, INVALID, UNAVAILABLE }
    synchronized Post saveReceipt(ReceiptQr receipt, boolean byItems, List<String> categories) {
        if(!readable)return Post.UNAVAILABLE;
        if(receipt==null||categories==null||receipt.total<=0||receipt.localDuplicateId.isEmpty())return Post.INVALID;
        int size=byItems?receipt.items.size():1;
        if(size<=0||categories.size()!=size||(byItems&&!receipt.complete))return Post.INVALID;
        for(String cat:categories)if(cat==null||!java.util.Arrays.asList(MainActivity.CATS).contains(cat))return Post.INVALID;
        java.util.HashSet<Long> ids=new java.util.HashSet<>();
        for(Expense e:items){
            if(receipt.localDuplicateId.equals(e.localReceiptId))return Post.DUPLICATE;
            ids.add(e.id);
        }
        int previous=items.size();long stamp=System.currentTimeMillis(),id=stamp;
        for(int i=0;i<size;i++){
            while(ids.contains(id))id++;
            ReceiptQr.Item line=byItems?receipt.items.get(i):null;
            String name=line==null?"紙本發票":line.name;
            if(name.codePointCount(0,name.length())>120)name=name.substring(0,name.offsetByCodePoints(0,120));
            Expense e=new Expense(id,receipt.date.toString(),line==null?receipt.total:line.amount,categories.get(i),name,stamp);
            e.localReceiptId=receipt.localDuplicateId;items.add(e);ids.add(id++);
        }
        if(save())return Post.SAVED;
        items.subList(previous,items.size()).clear();return Post.UNAVAILABLE;
    }

    /** 全部紀錄，新的在前。 */
    public synchronized List<Expense> all() {
        List<Expense> copy = new ArrayList<>(items);
        Collections.sort(copy, new Comparator<Expense>() {
            @Override
            public int compare(Expense a, Expense b) {
                return Long.compare(b.createdAt, a.createdAt);
            }
        });
        return copy;
    }

    /** 指定月份的紀錄，日期新的在前。prefix 格式 yyyy-MM。 */
    public synchronized List<Expense> forMonth(String prefix) {
        List<Expense> out = new ArrayList<>();
        for (Expense e : items) {
            if (e.date != null && e.date.startsWith(prefix)) out.add(e);
        }
        Collections.sort(out, new Comparator<Expense>() {
            @Override
            public int compare(Expense a, Expense b) {
                int c = b.date.compareTo(a.date);
                if (c != 0) return c;
                return Long.compare(b.createdAt, a.createdAt);
            }
        });
        return out;
    }

    public static double total(List<Expense> list) {
        double t = 0;
        for (Expense e : list) t += e.amount;
        return t;
    }
}
