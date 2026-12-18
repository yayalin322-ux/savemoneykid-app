package com.yayalin.savemoneykid;

import android.content.Context;
import android.content.SharedPreferences;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** On-device browsing counters only. No analytics transmission. */
final class ReviewFootprints {
    private final SharedPreferences products, events;
    ReviewFootprints(Context ctx){products=ctx.getSharedPreferences("local_review_products",0);events=ctx.getSharedPreferences("local_review_events",0);}
    void seenProduct(String id){
        if(!products.contains(id)&&products.getAll().size()>=1000)return;
        products.edit().putInt(id,Math.min(999999,products.getInt(id,0)+1)).apply();
    }
    void seenEvent(String id,String title){
        Set<String> seen=new HashSet<>(events.getStringSet("seen",java.util.Collections.emptySet()));
        if(seen.size()<1000)seen.add(id);
        events.edit().putStringSet("seen",seen).putString("latest",title).apply();
    }
    int eventCount(){return events.getStringSet("seen",java.util.Collections.emptySet()).size();}
    String latestEvent(){return events.getString("latest","");}
    int distinct(){return products.getAll().size();}
    long opens(){long count=0;for(Object number:products.getAll().values())if(number instanceof Integer)count+=(Integer)number;return count;}
    List<ReviewStory.Viewed> top(List<Catalog.Product> catalog){
        Map<String,?> counts=products.getAll();List<ReviewStory.Viewed> rows=new ArrayList<>();
        for(Catalog.Product product:catalog){
            Object count=counts.get(product.id);
            if(count instanceof Integer&&((Integer)count)>0)rows.add(new ReviewStory.Viewed(product.name,(Integer)count));
        }
        rows.sort(Comparator.comparingInt((ReviewStory.Viewed item)->item.count).reversed().thenComparing(item->item.title));
        return new ArrayList<>(rows.subList(0,Math.min(2,rows.size())));
    }
}
