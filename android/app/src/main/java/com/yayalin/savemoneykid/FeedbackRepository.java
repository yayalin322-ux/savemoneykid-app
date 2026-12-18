package com.yayalin.savemoneykid;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.UUID;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Anonymous by default, matching the currently enabled iOS feedback path. */
final class FeedbackRepository {
    static final String[] CATEGORIES={"功能異常","畫面顯示","記帳問題","優惠商品","功能建議","其他"};
    private static final int LIMIT=80;
    interface Storage { JSONObject read()throws Exception; void write(JSONObject data)throws Exception; }
    static final class Failure extends IOException {
        final int status;Failure(int status){super("Feedback failed");this.status=status;}
    }
    static final class Draft {
        final String idempotency,content,version,created;
        final int category;
        Draft(String idempotency,String content,String version,String created,int category){
            this.idempotency=idempotency;this.content=content;this.version=version;this.created=created;this.category=category;
        }
        static Draft make(String input,String version,int category,Instant now){
            String content=input.trim();int length=content.codePointCount(0,content.length());
            if(length<5||length>2000||category<0||category>=CATEGORIES.length)throw new IllegalArgumentException("Invalid feedback draft");
            return new Draft(UUID.randomUUID().toString(),content,version,now.toString(),category);
        }
        JSONObject payload()throws JSONException{
            return new JSONObject().put("content",content).put("category",category<4?"bug":category==4?"feedback":"other")
                .put("appVersion",version).put("platform","android").put("clientTime",created);
        }
        JSONObject record()throws JSONException{return new JSONObject().put("id",idempotency).put("content",content).put("version",version).put("time",created).put("category",category);}
        static Draft from(JSONObject value)throws JSONException{
            int category=value.getInt("category");if(category<0||category>=CATEGORIES.length)throw new JSONException("Invalid feedback category");
            return new Draft(value.getString("id"),value.getString("content"),value.getString("version"),value.getString("time"),category);
        }
        boolean same(Draft other){return other!=null&&idempotency.equals(other.idempotency)&&content.equals(other.content)&&version.equals(other.version)&&created.equals(other.created)&&category==other.category;}
    }
    static final class Report {
        final String id,receipt,category,preview,date;
        Report(String id,String receipt,String category,String preview,String date){
            this.id=id;this.receipt=receipt;this.category=category;this.preview=preview;this.date=date;
        }
        JSONObject record()throws JSONException{return new JSONObject().put("id",id).put("receipt",receipt).put("category",category).put("preview",preview).put("date",date);}
        static Report from(JSONObject value)throws JSONException{
            return new Report(value.getString("id"),value.getString("receipt"),value.getString("category"),value.getString("preview"),value.getString("date"));
        }
    }
    static final class State {
        final Draft pending;final List<Report> history;
        State(Draft pending,List<Report> history){this.pending=pending;this.history=Collections.unmodifiableList(history);}
    }
    private final Storage storage;private final MemberTransport.Call api;
    FeedbackRepository(Storage storage,MemberTransport.Call api){this.storage=storage;this.api=api;}
    synchronized State state()throws Exception{
        JSONObject raw=storage.read();JSONArray reports=raw.optJSONArray("history");
        JSONObject pending=raw.optJSONObject("pending");List<Report> history=new ArrayList<>();
        if(reports!=null)for(int i=0;i<reports.length();i++)history.add(Report.from(reports.getJSONObject(i)));
        return new State(pending==null?null:Draft.from(pending),history);
    }
    private void save(Draft pending,List<Report> history)throws Exception{
        JSONArray reports=new JSONArray();for(Report item:history)reports.put(item.record());
        JSONObject raw=new JSONObject().put("history",reports);if(pending!=null)raw.put("pending",pending.record());storage.write(raw);
    }
    synchronized State dropPending(Draft expected)throws Exception{
        State current=state();
        if(!expected.same(current.pending))throw new IOException("The draft changed");
        save(null,current.history);return new State(null,current.history);
    }
    synchronized State send(Draft confirmed)throws Exception{
        State state=state();
        if(state.pending!=null&&!confirmed.same(state.pending))throw new IOException("Another draft has an unknown result");
        if(state.history.size()>=LIMIT)throw new Failure(507);
        // Save the exact consented request before its first send. A lost reply keeps the same key and body.
        if(state.pending==null)save(confirmed,state.history);
        MemberTransport.Response response=api.execute("POST","/api/feedback",confirmed.payload().toString().getBytes(StandardCharsets.UTF_8),null,confirmed.idempotency);
        if(response.status!=200&&response.status!=201)throw new Failure(response.status);
        JSONObject outcome=response.json();String id=outcome.optString("id",""), token=outcome.optString("receiptToken","");
        if(!MemberTransport.allowed("GET","/api/feedback/"+id)||!MemberTransport.safeBearer(token))throw new IOException("Invalid feedback receipt");
        String date=outcome.optString("createdAt",confirmed.created);
        try{date=Instant.parse(date).toString();}catch(java.time.DateTimeException invalid){date=confirmed.created;}
        String message=confirmed.content;
        String excerpt=message.substring(0,message.offsetByCodePoints(0,Math.min(60,message.codePointCount(0,message.length()))));
        List<Report> history=new ArrayList<>(state.history);history.removeIf(item->item.id.equals(id));
        history.add(0,new Report(id,token,CATEGORIES[confirmed.category],excerpt,date));save(null,history);
        return new State(null,history);
    }
    synchronized State removeLocal(Report report)throws Exception{
        State current=state();List<Report> history=new ArrayList<>(current.history);
        if(!history.removeIf(item->item.id.equals(report.id)&&item.receipt.equals(report.receipt)))throw new IOException("Feedback record changed");
        save(current.pending,history);return new State(current.pending,history);
    }
    String reply(Report report)throws Exception{
        MemberTransport.Response result=api.execute("GET","/api/feedback/"+report.id,null,report.receipt,null);
        if(result.status!=200)throw new Failure(result.status);
        JSONObject json=result.json();if(!report.id.equals(json.optString("id","")))throw new IOException("Feedback receipt mismatch");
        JSONArray replies=json.optJSONArray("replies");
        if(replies!=null)for(int i=0;i<replies.length();i++){
            JSONObject reply=replies.optJSONObject(i);if(reply==null)continue;String content=reply.optString("content","").trim();
            if(!content.isEmpty())return content.substring(0,Math.min(4000,content.length()));
        }
        return "";
    }
}
