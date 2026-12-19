package com.yayalin.savemoneykid;

import java.util.*;

final class Catalog {
    private static final String[] DEMO_CATEGORIES = {"全部分類", "居家生活", "美妝保養", "3C 家電", "服飾內著", "食品飲料", "母嬰用品"};
    static volatile String[] CATEGORIES = {"全部分類"};
    static final String[] SORTS = {"預設排序", "價格由低到高", "價格由高到低", "折扣幅度", "新上架優先"};
    static final int CALENDAR_TOPIC = 3;
    static final String[] TOPICS = {"優惠活動", "降價排行", "歷史低點", "好康日曆", "最新收錄"};
    static final String[] TOPIC_NOTES = {"依酷澎活動分類逛", "較 30 天高點降最多", "現在就是紀錄最低價", "按日期看網站優惠", "近期新收錄的商品"};
    static final int[] TOPIC_ICONS = {R.drawable.smk_gift, R.drawable.smk_arrow, R.drawable.smk_book, R.drawable.smk_date, R.drawable.smk_clock};
    static final String[] SUGGESTIONS = {"保溫", "居家生活", "粉餅", "服飾", "3C 家電", "食品飲料"};
    static final class Product {
        final String id, name, category, keywords;
        final int icon, price, average, low30;
        final int[] history;
        final boolean newItem, limited;
        final String imageUrl, link, checkedAt;
        String pageSlug;
        boolean restricted;
        int homeAverage, homeHighest;
        boolean homeHistoryLow,homeNew,homeTimeLimited;
        Product(String id, String name, int cat, String keywords, int icon, int price, int avg, boolean fresh, boolean limited, int... hist) {
            this(id,name,DEMO_CATEGORIES[cat],keywords,icon,price,avg,fresh,limited,0,null,null,"",hist);
        }
        Product(String id, String name, String cat, String keywords, int icon, int price, int avg, boolean fresh, boolean limited, int low30, String imageUrl, String link, String checkedAt, int... hist) {
            this.id=id; this.name=name; this.category=cat; this.keywords=keywords; this.icon=icon;
            this.restricted=LocalAgeGate.restrictedText(name,cat,keywords);
            this.price=price; this.average=Math.max(avg,price); this.history=hist; this.newItem=fresh; this.limited=limited;
            this.homeAverage=avg; this.homeHighest=Arrays.stream(hist).max().orElse(price);
            this.homeHistoryLow=limited; this.homeNew=fresh; this.homeTimeLimited=limited;
            this.low30=low30; this.imageUrl=imageUrl==null||imageUrl.isEmpty()?null:imageUrl;
            this.link=link==null||link.isEmpty()?null:link; this.checkedAt=checkedAt==null?"":checkedAt;
        }
        String shareUrl() {
            if (pageSlug != null && !pageSlug.isEmpty() && !pageSlug.equals(".") && !pageSlug.equals("..")) {
                return "https://savemoneykid.yayalin.com/products/" + android.net.Uri.encode(pageSlug);
            }
            return SiteEvents.safeLink(link == null ? "" : link);
        }
        int low() {int m=low30>0?low30:Integer.MAX_VALUE;for(int v:history)m=Math.min(m,v);return m==Integer.MAX_VALUE?price:m;}
        int pastLow() {
            int low=Integer.MAX_VALUE;
            for(int i=0;i<history.length-1;i++)low=Math.min(low,history[i]);
            if(low30>0)low=Math.min(low,low30);
            return low==Integer.MAX_VALUE?price:low;
        }
        int suggestedTarget(){return Math.min(pastLow(),price);}
        int homeDrop(){return relativeTo(homeHighest);}
        int homeBelowAverage(){return relativeTo(homeAverage);}
        private int relativeTo(int base){return base<=0?0:Math.max(0,(int)((1d-(double)price/base)*100));}
        int discount() {return average > 0 ? Math.max(0, (int)((average-price)*100L/average)) : 0;}
        boolean matches(String q) {
            String text = normalized(name + " " + category + " " + keywords);
            for (String token : normalized(q).split("\\s+")) if (!text.contains(token)) return false;
            return true;
        }
    }
    private static String normalized(String s) {return java.text.Normalizer.normalize(s,java.text.Normalizer.Form.NFKC).trim().toLowerCase(Locale.ROOT);}
    private static Product p(String id,String n,int cat,String k,int icon,int price,int avg,boolean fresh,boolean limited,int... h){return new Product(id,n,cat,k,icon,price,avg,fresh,limited,h);}
    private static Product s(String id,String n,int cat,String k,int icon,int price,int avg,boolean fresh,boolean limited) {
        return p(id,n,cat,k,icon,price,avg,fresh,limited,avg+76,avg+18,avg-12,price+23,price-15,price+9,price);
    }
    private static final List<Product> DEMO = Collections.unmodifiableList(Arrays.asList(
        p("demo-3","康寧 Snapware 保溫隨行杯 800ml",1,"陶瓷 不鏽鋼",R.drawable.smk_cup,408,520,false,false,590,560,520,499,460,430,408),
        p("demo-1","AGE20'S 光澤爆水粉餅 BE-21",2,"防曬 SPF50+ 底妝",R.drawable.smk_compact,835,980,false,false,1120,1080,980,950,899,860,835),
        p("demo-2","KOLKO 前開擴充行李箱 24 吋",1,"旅行 星耀黑",R.drawable.smk_case,1299,1590,true,true,1790,1690,1590,1490,1399,1350,1299),
        p("demo-4","香草甜心 無鋼圈背心內衣褲組",4,"無痕 蕾絲",R.drawable.smk_shirt,295,390,true,false,450,420,390,360,330,310,295),
        p("demo-5","MI MI LEO 透氣平口褲 3 件組",4,"台灣製",R.drawable.smk_shirt,414,480,true,true,520,500,480,399,440,420,414),
        p("demo-6","莎莉絲 竹炭抑菌四角褲 6 件組",4,"男士",R.drawable.smk_shirt,647,720,false,true,780,750,720,700,620,660,647),
        s("sample-07","折疊式鋁合金筆電架",3,"支架 散熱",R.drawable.smk_device,499,650,true,false),
        s("sample-08","燕麥脆片 320g",5,"早餐 穀物",R.drawable.smk_food,169,205,false,true),
        s("sample-09","矽膠分隔餐盤",6,"兒童 副食品",R.drawable.smk_baby,265,320,true,false),
        s("sample-10","雙層玻璃咖啡杯 350ml",1,"咖啡 隔熱",R.drawable.smk_cup,258,319,true,false),
        s("sample-11","無香料保濕乳 200ml",2,"乳液 保養",R.drawable.smk_bottle,359,440,false,false),
        s("sample-12","迷你藍牙喇叭",3,"音響 無線",R.drawable.smk_device,579,740,true,true),
        s("sample-13","原味堅果 250g",5,"腰果 零食",R.drawable.smk_food,245,288,false,false),
        s("sample-14","有機棉口水巾 3 入",6,"寶寶 圍兜",R.drawable.smk_baby,179,230,false,true),
        s("sample-15","旅行壓縮收納袋 4 入",1,"行李 衣物",R.drawable.smk_bag,328,465,true,false),
        s("sample-16","透明防曬凝露 50ml",2,"防曬 保養",R.drawable.smk_bottle,289,385,true,false),
        s("sample-17","純棉落肩短袖上衣",4,"短袖 T 恤",R.drawable.smk_shirt,319,425,false,true),
        s("sample-18","USB-C 充電線 2 公尺",3,"手機 充電",R.drawable.smk_device,195,259,false,false),
        s("sample-19","焙茶茶包 20 入",5,"飲料 沖泡",R.drawable.smk_food,149,199,true,false),
        s("sample-20","兒童防漏水壺 350ml",6,"幼兒 飲水",R.drawable.smk_bottle,299,355,true,false),
        s("sample-21","不鏽鋼便當盒 700ml",1,"餐盒 保鮮",R.drawable.smk_food,449,580,false,true),
        s("sample-22","溫和卸妝凝膠 150ml",2,"清潔 卸妝",R.drawable.smk_bottle,249,330,false,false),
        s("sample-23","無線靜音滑鼠",3,"電腦 滑鼠",R.drawable.smk_device,389,510,true,false),
        s("sample-24","羊毛混紡短襪 3 雙",4,"襪子",R.drawable.smk_shirt,229,299,true,true),
        s("sample-25","冷泡烏龍茶包 15 入",5,"飲料 無糖",R.drawable.smk_food,179,219,false,false),
        s("sample-26","兒童短柄矽膠湯匙 2 支",6,"幼兒 副食品",R.drawable.smk_baby,159,195,false,false),
        s("sample-27","可堆疊透明收納盒",1,"桌面 整理",R.drawable.smk_case,199,279,true,false),
        s("sample-28","防水眉筆 自然棕",2,"彩妝 眉妝",R.drawable.smk_compact,159,217,true,true),
        s("sample-29","溫控快煮壺 0.8L",3,"家電 沖泡",R.drawable.smk_device,949,1190,false,true),
        s("sample-30","輕量可折購物袋",4,"帆布 環保袋",R.drawable.smk_bag,229,280,true,false)
    ));
    static volatile List<Product> ALL = Collections.emptyList();
    private static volatile boolean remote;
    static boolean usingRemote(){return remote;}
    private static int iconFor(String name){
        if(name.matches(".*(飲料|咖啡|茶|水|飲|食品|零食|堅果|米|麵|油品|調味).*"))return R.drawable.smk_food;
        if(name.matches(".*(嬰|寶寶|兒童|幼).*"))return R.drawable.smk_baby;
        if(name.matches(".*(妝|保養|乳液|面膜|防曬|洗髮|沐浴|潔|眉|唇).*"))return R.drawable.smk_bottle;
        if(name.matches(".*(3C|電腦|手機|充電|滑鼠|鍵盤|耳機|喇叭|家電|吸塵|吹風機|電風扇|快煮).*"))return R.drawable.smk_device;
        if(name.matches(".*(衣|褲|襪|內著|外套|裙).*"))return R.drawable.smk_shirt;
        if(name.matches(".*(杯|壺|保溫).*"))return R.drawable.smk_cup;
        if(name.matches(".*(箱|袋|收納|包).*"))return R.drawable.smk_case;
        return R.drawable.smk_bag;
    }
    static synchronized int useRemote(String json){
        try{
            org.json.JSONArray arr=new org.json.JSONObject(json).getJSONArray("products");
            ArrayList<Product> out=new ArrayList<>();ArrayList<String> cats=new ArrayList<>();cats.add("全部分類");
            java.time.Instant now=java.time.Instant.now();
            java.util.HashSet<Long> ids=new java.util.HashSet<>();
            for(int i=0;i<arr.length();i++){
                org.json.JSONObject o=arr.optJSONObject(i);if(o==null)continue;
                String name=o.optString("displayName","").trim();int price=o.optInt("currentPrice",-1);
                long id=o.optLong("id",-1);
                if(name.isEmpty()||price<0||id<=0||!ids.add(id))continue;
                String cat=o.optString("category","酷澎商品").trim();if(cat.isEmpty())cat="酷澎商品";if(!cats.contains(cat))cats.add(cat);
                ArrayList<Integer> hist=new ArrayList<>();org.json.JSONArray sp=o.optJSONArray("sparkline30d");
                if(sp!=null)for(int j=0;j<sp.length();j++){org.json.JSONObject pt=sp.optJSONObject(j);if(pt==null)continue;int v=pt.optInt("price",-1);if(v>0)hist.add(v);}
                int historyMean = hist.isEmpty()?price:(int)(hist.stream().mapToLong(Integer::longValue).sum()/hist.size());
                int historyHigh = hist.stream().mapToInt(Integer::intValue).max().orElse(price);
                if(hist.isEmpty()||hist.get(hist.size()-1)!=price)hist.add(price);
                int[] h=new int[hist.size()];for(int j=0;j<h.length;j++)h[j]=hist.get(j);
                boolean fresh=false;String created=o.optString("createdAt","");
                try{fresh=!created.isEmpty()&&java.time.Duration.between(java.time.Instant.parse(created),now).toDays()<8;}catch(Exception ignored){}
                Product product = new Product("cp"+id,name,cat,"",iconFor(name),price,o.optInt("recentHighPrice",price),fresh,
                        o.optBoolean("isAtRecordedLow",false),o.optInt("lowestRecordedPrice",price),o.optString("imageUrl",""),
                        o.optString("affiliateUrl",o.optString("coupangUrl","")),o.optString("lastPriceCheckedAt",""),h);
                product.homeAverage=historyMean;
                product.homeHighest=o.optInt("highestRecordedPrice",historyHigh);
                product.homeHistoryLow=o.optBoolean("isAtRecordedLow",false);
                product.homeNew=o.optInt("historyCount",99)<=2;
                product.homeTimeLimited=o.optDouble("discountFrom30dHighPercent",0)>=15d;
                product.pageSlug = o.isNull("slug") ? null : o.optString("slug").trim();
                product.restricted |= LocalAgeGate.restricted(o) || LocalAgeGate.restrictedText(product.pageSlug,o.optString("seoTitle"),o.optString("seoDescription"));
                out.add(product);
            }
            if(out.isEmpty())return -1;
            ALL=Collections.unmodifiableList(out);CATEGORIES=cats.toArray(new String[0]);remote=true;
            return out.size();
        }catch(Exception e){return -1;}
    }
    static synchronized void resetPublicCache(){ALL=Collections.emptyList();CATEGORIES=new String[]{"全部分類"};remote=false;}
    // Test fixtures only; the App never calls this when offline.
    static synchronized void useDemo(){ALL=DEMO;CATEGORIES=DEMO_CATEGORIES;remote=false;}
    static Product byId(String id) { for (Product p : ALL) if (p.id.equals(id)) return p; return null; }
    static List<Product> select(String query, int cat, int sort, boolean lowOnly) {
        List<Product> out=new ArrayList<>();
        String[] names=CATEGORIES;
        String category=cat>0&&cat<names.length?names[cat]:null;
        for (Product p : ALL) if ((category==null||p.category.equals(category)) && (!lowOnly||p.price==p.low()) && p.matches(query)) out.add(p);
        if(sort==1) out.sort(Comparator.comparingInt(p->p.price));
        if(sort==2) out.sort(Comparator.comparingInt((Product p)->p.price).reversed());
        if(sort==3) out.sort(Comparator.comparingInt(Product::discount).reversed());
        if(sort==4) out.sort(Comparator.comparingInt(p -> (p.newItem?0:2)+(p.limited?0:1)));
        return out;
    }
    static List<Product> recommendations(Product seed, String goal) {
        List<Product> out=new ArrayList<>(ALL);
        if(seed!=null) {out.remove(seed);out.sort(Comparator.comparing(p -> !p.category.equals(seed.category)));}
        else if("deals".equals(goal)) out.sort(Comparator.comparingInt(p -> (p.newItem?0:2)+(p.limited?0:1)));
        else out.sort(Comparator.comparingInt(Product::discount).reversed());
        return out;
    }
}
