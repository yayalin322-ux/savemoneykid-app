package com.yayalin.savemoneykid;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Prefers verified public catalog attributes; never invents a price or category for ranking. */
final class RecommendationPolicy {
    static final String[] TAGS={"美妝保養","3C 家電","居家生活","服飾內著","食品飲料","母嬰用品"};
    static final String[] SORT={"預設","依我的偏好推薦","先看低價商品"};
    static boolean picked(Catalog.Product p,Set<String> priorities){
        for(String tag:priorities){String tight=tag.replace(" ","");
            if(!tight.isEmpty()&&p.category.replace(" ","").contains(tight))return true;
        }
        return false;
    }
    static List<Catalog.Product> section(List<Catalog.Product> items, boolean deals,Set<String> tags){
        List<Catalog.Product> chosen=new ArrayList<>();
        for(Catalog.Product item:items)if(deals?(item.newItem||item.limited):(item.limited||item.discount()>0))chosen.add(item);
        Comparator<Catalog.Product> ranking=Comparator.comparing((Catalog.Product item)->!picked(item,tags));
        ranking=deals?ranking.thenComparing(item->!item.limited).thenComparingInt(item->item.price):ranking.thenComparing(Comparator.comparingInt(Catalog.Product::discount).reversed());
        chosen.sort(ranking.thenComparing(item->item.id));return chosen;
    }
    static List<Catalog.Product> browse(List<Catalog.Product> items,boolean deals,Set<String> tags,int style){
        if(style==2){List<Catalog.Product> sorted=new ArrayList<>(items);sorted.sort(Comparator.comparingInt((Catalog.Product p)->p.price).thenComparing(p->p.id));return sorted;}
        Map<String,Catalog.Product> ranked=new LinkedHashMap<>();
        for(Catalog.Product item:section(items,deals,tags))ranked.put(item.id,item);
        for(Catalog.Product item:items)ranked.putIfAbsent(item.id,item);
        return new ArrayList<>(ranked.values());
    }
}
