package com.yayalin.savemoneykid;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** A share-safe projection: category and amount, never an expense note, invoice ID or carrier. */
final class ReviewStory {
    static final int CREAM=0xFFFFFEF9, YELLOW=0xFFF5CD52, PEACH=0xFFFBE4DC;
    static final class Bar {
        final String name,value;final double ratio;
        Bar(String name,double ratio,String value){this.name=name;this.ratio=ratio;this.value=value;}
    }
    static final class Page {
        final String label,headline,sub;
        final List<Bar> bars;
        final Double countTarget;
        final int fill;
        Page(String label,String headline,String sub,int fill,List<Bar> bars,Double countTarget){
            this.label=label;this.headline=headline;this.sub=sub;this.fill=fill;this.bars=java.util.Collections.unmodifiableList(new ArrayList<>(bars));this.countTarget=countTarget;
        }
    }
    static final class Viewed {
        final String title;final int count;
        Viewed(String title,int count){this.title=title;this.count=count;}
    }
    static String name(LedgerStats.Period period){
        switch(period){case WEEK:return "每週回顧";case YEAR:return "每年回顧";default:return "每月回顧";}
    }
    private static final String[] TIPS={"早餐自己帶，一週就能省下一餐。","便當換成自煮或員工餐，差距很可觀。","少一次外食，月底就多一筆存款。","手搖飲改自備水壺，一個月差好幾百。","點心前先喝水等十分鐘。","聚餐前先定預算。","短程走路或騎車，也能省下車資。","旅遊先存專款，玩起來才安心。","檢查資費方案，看看有沒有更便宜的選擇。","想買先放購物車三天。","日用品趁檔期補貨。","居家大筆支出先比價。","娛樂設個月額度。","保健品先看需不需要。","課程先試聽再買。","人情支出編固定額度。","投資前先留緊急預備金。","留意零星開銷，記下來比較容易追蹤。"};
    static List<Page> build(LedgerStats.Period period,int offset,LocalDate today,List<Expense> ledger, List<Viewed> viewed,int distinct,long opens,int events,String eventTitle,long cartSavings){
        LedgerStats current=new LedgerStats(period,offset,today,ledger), prior=new LedgerStats(period,offset-1,today,ledger);
        List<Page> story=new ArrayList<>();
        add(story,"省錢屁孩日記",name(period),current.label(),YELLOW);
        if(distinct>0)add(story,"你的足跡","逛了 "+distinct+" 件商品","共點開 "+opens+" 次",CREAM);
        for(Viewed item:viewed)add(story,"最常逛的商品",item.title,"這陣子點開看了 "+item.count+" 次",CREAM);
        if(events>0)add(story,"你的足跡","關注了 "+events+" 個優惠檔期",eventTitle.isEmpty()?"好康日曆同步自本站":"最近看："+eventTitle,CREAM);
        int count=current.rows.size();double total=current.total;
        add(story,"你的足跡","記了 "+count+" 筆帳","每一筆都算數",CREAM);
        String spent=period==LedgerStats.Period.WEEK?"這週花了":period==LedgerStats.Period.YEAR?"這一年花了":"這個月花了";
        story.add(new Page(spent,MainActivity.money(total),"共 "+count+" 筆紀錄",CREAM,java.util.Collections.emptyList(),total));
        LocalDate last=current.endExclusive.minusDays(1), cut=today.isBefore(last)?today:last;
        long n=period==LedgerStats.Period.YEAR?ChronoUnit.MONTHS.between(current.start,cut.withDayOfMonth(1))+1:ChronoUnit.DAYS.between(current.start,cut)+1;
        add(story,"平均消費",(period==LedgerStats.Period.YEAR?"月均 ":"日均 ")+MainActivity.money(Math.floor(total/Math.max(1,n))),"看平均，抓節奏",CREAM);
        String prev=period==LedgerStats.Period.WEEK?"上週":period==LedgerStats.Period.YEAR?"去年":"上月";
        if(prior.total>0){
            long change=(long)((total/prior.total-1)*100);
            add(story,"跟"+prev+"比",change==0?"支出持平":(change<0?"少花 ":"多花 ")+Math.abs(change)+"%",change<=0?"繼續保持":"下期一起拉回來",change<=0?YELLOW:PEACH);
        }else add(story,"跟"+prev+"比","第一期回顧",prev+"沒有紀錄，從這期開始累積",CREAM);
        Map<String,Double> byCat=new HashMap<>();Expense biggest=null;
        for(Expense e:current.rows){
            String category=e.cat==null||e.cat.isEmpty()?"其他":e.cat;
            byCat.merge(category,e.amount,Double::sum);
            if(biggest==null||e.amount>biggest.amount)biggest=e;
        }
        List<Map.Entry<String,Double>> ranks=new ArrayList<>(byCat.entrySet());ranks.sort(Comparator.<Map.Entry<String,Double>>comparingDouble(Map.Entry::getValue).reversed().thenComparing(Map.Entry::getKey));
        List<Bar> top=new ArrayList<>();
        for(int i=0;i<Math.min(3,ranks.size());i++){
            Map.Entry<String,Double> row=ranks.get(i);top.add(new Bar(row.getKey(),row.getValue()/total,MainActivity.money(row.getValue())));
        }
        if(!top.isEmpty())story.add(new Page("花在哪","前 "+top.size()+" 名分類","佔比一目了然",CREAM,top,null));
        for(int i=0;i<top.size();i++){
            Bar item=top.get(i);
            story.add(new Page("第 "+(i+1)+" 名分類",item.name,item.value+" · 佔 "+(int)(item.ratio*100)+"%",PEACH,java.util.Collections.singletonList(new Bar("",item.ratio,"")),null));
        }
        if(biggest!=null)add(story,"最大一筆",MainActivity.money(biggest.amount),biggest.cat+(biggest.subcategory==null?"":" · "+biggest.subcategory)+" · "+biggest.date,CREAM);
        if(cartSavings>0)add(story,"會省的本事","約省下 "+MainActivity.money(cartSavings),"購物車裡的商品比 30 天高點便宜的估算",YELLOW);
        if(!top.isEmpty()){
            int category=java.util.Arrays.asList(ExpenseCategories.categories()).indexOf(top.get(0).name);
            if(category>=0)add(story,"省錢小提醒",top.get(0).name,TIPS[category],YELLOW);
        }
        add(story,"省錢屁孩日記","繼續記，"+(period==LedgerStats.Period.WEEK?"下週":period==LedgerStats.Period.YEAR?"明年":"下個月")+"再看","每一筆都只存在你的手機裡",YELLOW);
        return java.util.Collections.unmodifiableList(story);
    }
    private static void add(List<Page> story,String label,String headline,String sub,int fill){story.add(new Page(label,headline,sub,fill,java.util.Collections.emptyList(),null));}
}
