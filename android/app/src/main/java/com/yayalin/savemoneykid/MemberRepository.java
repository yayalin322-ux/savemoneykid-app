package com.yayalin.savemoneykid;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Base64;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.Objects;
import java.util.Set;
import java.util.function.Supplier;
import org.json.JSONArray;
import org.json.JSONObject;

/** One ephemeral native session. Browser cookies and feedback receipts are never account credentials. */
final class MemberRepository {
    static final String CHALLENGE="/api/account/native/challenge", EXCHANGE="/api/account/native/session";
    static final String REVIEW_SESSION="/api/account/review/session", REVIEW_PROFILE="/api/account/review/profile", REVIEW_DELETION="/api/account/review/deletion";
    static final String PROFILE="/api/account/profile", DELETION="/api/account/deletion";
    static final ZoneId TAIPEI=ZoneId.of("Asia/Taipei");
    static final String[] OCCUPATIONS={"student","tech_engineering","manufacturing","finance_insurance","education_research","healthcare_care","public_safety","admin_hr","sales_marketing","retail_services","food_hospitality","design_media","construction","logistics_transport","agriculture","freelance","self_employed","household_care","job_seeking","retired","other"};
    static final String[] OCCUPATION_LABELS={"學生","資訊科技／工程","製造／技術","金融／保險","教育／研究","醫療／照護","公務／軍警消","行政／人資","業務／行銷","零售／服務","餐飲／旅宿","設計／媒體","建築／營造","物流／運輸","農林漁牧","自由工作者","自營／創業","家務／家庭照顧","待業／求職中","退休","其他"};
    static final class Failure extends IOException {
        final String code;final int status;
        Failure(String code,int status){super("Member action failed");this.code=code;this.status=status;}
    }
    static final class ProfileConflict extends IOException {
        final Profile latest;
        ProfileConflict(Profile latest){super("Member profile revision changed");this.latest=latest;}
    }
    static final class DeletionChanged extends IOException {
        final Pending latest;
        DeletionChanged(Pending latest){super("Member deletion request changed");this.latest=latest;}
    }
    static final class Session {
        private final String token;
        final String subject,label;
        final Instant expiry;
        final boolean review;
        private final long generation;
        Session(String token,String subject,String label,Instant expiry,long generation,boolean review){
            this.token=token;this.subject=subject;this.label=label;this.expiry=expiry;this.generation=generation;this.review=review;
        }
    }
    static final class Challenge {
        final String id,nonce;
        final Instant expiry;
        Challenge(String id,String nonce,Instant expiry){this.id=id;this.nonce=nonce;this.expiry=expiry;}
    }
    static final class Attempt {
        final long epoch;
        final Session previous;
        final boolean review;
        private Challenge challenge;
        private boolean used;
        Attempt(long epoch,Session previous,boolean review){this.epoch=epoch;this.previous=previous;this.review=review;}
    }
    static final class Fields {
        final String gender,birthDate,occupation;
        Fields(String gender,String birthDate,String occupation){this.gender=gender;this.birthDate=birthDate;this.occupation=occupation;}
        Fields validate(Instant now)throws IOException{
            if(gender!=null&&(gender.codePointCount(0,gender.length())>32||gender.codePoints().anyMatch(cp->Character.isISOControl(cp)||cp==0x2028||cp==0x2029)))throw new Failure("invalid_gender",0);
            if(occupation!=null&&!java.util.Arrays.asList(OCCUPATIONS).contains(occupation))throw new Failure("invalid_occupation",0);
            if(birthDate!=null){
                try{
                    if(!birthDate.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}"))throw new IllegalArgumentException();
                    LocalDate date=LocalDate.parse(birthDate);
                    if(date.getYear()<1900||date.isAfter(now.atZone(TAIPEI).toLocalDate()))throw new IllegalArgumentException();
                }catch(IllegalArgumentException|java.time.DateTimeException bad){throw new Failure("invalid_birth_date",0);}
            }
            return this;
        }
        JSONObject json()throws Exception{return new JSONObject().put("gender",wire(gender)).put("birthDate",wire(birthDate)).put("occupation",wire(occupation));}
        private static Object wire(String value){return value==null?JSONObject.NULL:value;}
        static Fields parse(JSONObject body)throws Exception{return new Fields(field(body,"gender"),field(body,"birthDate"),field(body,"occupation"));}
        private static String field(JSONObject body,String key)throws Exception{
            Object value=body.get(key);if(value==JSONObject.NULL)return null;
            if(!(value instanceof String))throw new Failure("invalid_response",0);return (String)value;
        }
        String at(int i){return i==0?gender:i==1?birthDate:occupation;}
    }
    static final class Profile {
        final long revision;final Fields fields;final boolean occupationNeedsReview;
        Profile(long revision,Fields fields,boolean occupationNeedsReview){this.revision=revision;this.fields=fields;this.occupationNeedsReview=occupationNeedsReview;}
    }
    static final class Merge {
        final Fields keepingEdits,keepingServer;
        final Set<Integer> overlapping;
        Merge(Fields keepingEdits,Fields keepingServer,Set<Integer> overlapping){this.keepingEdits=keepingEdits;this.keepingServer=keepingServer;this.overlapping=Collections.unmodifiableSet(overlapping);}
    }
    static Merge merge(Profile base,Fields draft,Profile latest){
        String[] edits={latest.fields.gender,latest.fields.birthDate,latest.fields.occupation}, server=edits.clone();
        Set<Integer> overlaps=new LinkedHashSet<>();
        for(int i=0;i<3;i++){
            String old=base.fields.at(i),desired=draft.at(i),current=latest.fields.at(i);
            if(Objects.equals(desired,old))continue;
            edits[i]=desired;
            boolean serverChanged=!Objects.equals(old,current)||i==2&&base.occupationNeedsReview!=latest.occupationNeedsReview;
            if(serverChanged&&!Objects.equals(desired,current))overlaps.add(i);else server[i]=desired;
        }
        return new Merge(new Fields(edits[0],edits[1],edits[2]),new Fields(server[0],server[1],server[2]),overlaps);
    }
    static final class Pending {
        final String id;final Instant requested,cancelBy;private final Session session;
        Pending(String id,Instant requested,Instant cancelBy,Session session){this.id=id;this.requested=requested;this.cancelBy=cancelBy;this.session=session;}
        boolean canCancel(Instant time){return time.isBefore(cancelBy);}
    }
    private final MemberTransport.Call api;
    private final Supplier<Instant> clock;
    private final String audience;
    private Session session;
    private long generation,epoch;
    private Attempt authentication;
    MemberRepository(String audience,MemberTransport.Call api,Supplier<Instant> clock){this.audience=audience;this.api=api;this.clock=clock;}
    static boolean clientId(String text){return text!=null&&text.matches("[0-9]{4,24}-[A-Za-z0-9_-]{6,100}\\.apps\\.googleusercontent\\.com");}
    synchronized Session current(){
        if(session!=null&&!clock.get().isBefore(session.expiry)){session=null;epoch++;authentication=null;}
        return session;
    }
    synchronized Attempt begin(boolean reauth)throws Failure{
        if(!clientId(audience))throw new Failure("not_configured",0);
        return beginAttempt(reauth,false);
    }
    synchronized Attempt beginReview(boolean reauth)throws Failure{return beginAttempt(reauth,true);}
    private Attempt beginAttempt(boolean reauth,boolean review)throws Failure{
        Session prior=current();
        if(reauth&&(prior==null||prior.review!=review))throw new Failure("session_required",401);
        if(!reauth&&prior!=null)throw new Failure("session_changed",0);
        if(authentication!=null)throw new Failure("busy",0);
        authentication=new Attempt(++epoch,reauth?prior:null,review);return authentication;
    }
    synchronized void abandon(Attempt expected){if(authentication==expected){authentication=null;epoch++;}}
    private synchronized void check(Attempt expected)throws Failure{
        if(authentication!=expected||epoch!=expected.epoch||expected.previous!=null&&expected.previous!=current())throw new Failure("session_changed",0);
    }
    Challenge challenge(Attempt attempt)throws Exception{
        check(attempt);if(attempt.review)throw new Failure("invalid_proof",0);Session prior=attempt.previous;
        MemberTransport.Response result=call("POST",CHALLENGE,new JSONObject().put("purpose",prior==null?"sign_in":"reauth"),prior);
        if(result.status!=200){invalidateOnUnauthorized(prior,result.status);throw failure(result);}
        JSONObject json=result.json();Instant now=clock.get(),end=utc(json.getString("expiresAt"));
        String id=json.getString("challengeId"),nonce=json.getString("nonce");
        if(json.getInt("version")!=1||!opaqueId(id)||nonce.length()<12||nonce.length()>512||!MemberTransport.safeBearer(nonce)||!end.isAfter(now)||end.isAfter(now.plusSeconds(330)))throw new Failure("invalid_response",0);
        Challenge verified=new Challenge(id,nonce,end);
        synchronized(this){check(attempt);attempt.challenge=verified;}
        return verified;
    }
    Session finish(Attempt attempt,Challenge challenge,String idToken)throws Exception{
        synchronized(this){
            check(attempt);if(attempt.review||attempt.used||attempt.challenge!=challenge)throw new Failure("invalid_proof",0);attempt.used=true;
        }
        Instant now=clock.get();Session prior=attempt.previous;
        if(!challenge.expiry.isAfter(now))throw new Failure("expired_challenge",0);
        Proof proof=inspect(idToken,audience,challenge.nonce,now);
        if(prior!=null&&!prior.subject.equals(proof.subject))throw new Failure("account_mismatch",409);
        check(attempt);
        MemberTransport.Response response=call("POST",EXCHANGE,new JSONObject().put("challengeId",challenge.id).put("idToken",idToken),prior);
        if(response.status!=200){invalidateOnUnauthorized(prior,response.status);throw failure(response);}
        JSONObject wire=response.json();String token=wire.getString("accessToken");Instant expires=utc(wire.getString("expiresAt"));now=clock.get();
        if(wire.getInt("version")!=1||!"Bearer".equals(wire.getString("tokenType"))||!MemberTransport.safeBearer(token)||!expires.isAfter(now)||expires.isAfter(now.plusSeconds(930)))throw new Failure("invalid_response",0);
        Session issued;
        try{
            synchronized(this){check(attempt);issued=new Session(token,proof.subject,proof.label,expires,++generation,false);session=issued;authentication=null;}
        }catch(Failure gone){revokeToken(token,false);throw gone;}
        return issued;
    }
    Session finishReview(Attempt attempt,String username,String password)throws Exception{
        synchronized(this){
            check(attempt);if(!attempt.review||attempt.used)throw new Failure("invalid_review_credentials",0);attempt.used=true;
        }
        if(username==null||!username.matches("[A-Za-z0-9_.@+\\-]{1,128}")||password==null||password.isEmpty()||password.length()>256||password.codePoints().anyMatch(Character::isISOControl))
            throw new Failure("invalid_review_credentials",0);
        Session prior=attempt.previous;
        JSONObject payload=new JSONObject().put("version",1).put("username",username).put("password",password);
        MemberTransport.Response response=call("POST",REVIEW_SESSION,payload,prior);
        if(response.status!=200)throw failure(response);
        JSONObject wire=response.json();String token=wire.getString("accessToken"), subject=wire.getString("subject");
        Instant expires=utc(wire.getString("expiresAt")),now=clock.get();
        if(wire.getInt("version")!=1||!"Bearer".equals(wire.getString("tokenType"))||!MemberTransport.safeBearer(token)
            ||!subject.matches("[A-Za-z0-9_-]{1,128}")||!expires.isAfter(now)||expires.isAfter(now.plusSeconds(930)))throw new Failure("invalid_response",0);
        String identity="review:"+subject;
        Session issued;
        try{
            synchronized(this){
                check(attempt);
                if(prior!=null&&!prior.subject.equals(identity))throw new Failure("review_identity_changed",409);
                issued=new Session(token,identity,"審查用帳號",expires,++generation,true);session=issued;authentication=null;
            }
        }catch(Failure gone){revokeToken(token,true);throw gone;}
        return issued;
    }
    synchronized Session signOut(){Session old=session;session=null;authentication=null;epoch++;return old;}
    void revoke(Session old){if(old!=null)revokeToken(old.token,old.review);}
    private void revokeToken(String token,boolean review){try{api.execute("DELETE",review?REVIEW_SESSION:EXCHANGE,null,token,null);}catch(Exception ignored){}}
    private synchronized void require(Session expected)throws Failure{if(expected==null||expected!=current())throw new Failure("session_changed",0);}
    private synchronized void invalidateOnUnauthorized(Session expected,int status){if(status==401&&expected!=null&&session==expected)signOut();}
    private MemberTransport.Response bound(String verb,String path,JSONObject body,Session expected)throws Exception{
        require(expected);MemberTransport.Response reply=call(verb,path,body,expected);require(expected);
        if(reply.status==401){invalidateOnUnauthorized(expected,401);throw failure(reply);}return reply;
    }
    Profile profile(Session expected)throws Exception{return parseProfile(success(bound("GET",expected.review?REVIEW_PROFILE:PROFILE,null,expected)),clock.get());}
    Profile save(Session expected,long revision,Fields fields,boolean clearLegacy)throws Exception{
        if(revision<0||revision>=Long.MAX_VALUE||clearLegacy&&fields.occupation!=null)throw new Failure("invalid_request",0);
        fields.validate(clock.get());JSONObject payload=new JSONObject().put("version",1).put("revision",revision).put("profile",fields.json());
        if(clearLegacy)payload.put("clearLegacyOccupation",true);
        MemberTransport.Response result=bound("PUT",expected.review?REVIEW_PROFILE:PROFILE,payload,expected);
        if(result.status==409){
            JSONObject conflict=result.json();if(!"revision_conflict".equals(conflict.optString("error")))throw new Failure("invalid_response",409);
            Profile latest=parseProfile(conflict.getJSONObject("latest"),clock.get());if(latest.revision<=revision)throw new Failure("invalid_response",409);
            throw new ProfileConflict(latest);
        }
        Profile updated=parseProfile(success(result),clock.get());if(updated.revision!=revision+1)throw new Failure("invalid_response",0);
        return updated;
    }
    Pending deletion(Session expected)throws Exception{return parseDeletion(success(bound("GET",expected.review?REVIEW_DELETION:DELETION,null,expected)),expected);}
    Pending requestDeletion(Session expected)throws Exception{
        Pending pending=parseDeletion(success(bound("POST",expected.review?REVIEW_DELETION:DELETION,new JSONObject().put("confirm",true),expected)),expected);
        if(pending==null)throw new Failure("invalid_response",0);return pending;
    }
    void cancel(Session expected,Pending pending)throws Exception{
        if(pending==null||pending.session!=expected||!pending.canCancel(clock.get()))throw new Failure("stale_deletion",0);
        MemberTransport.Response reply=bound("DELETE",expected.review?REVIEW_DELETION:DELETION,new JSONObject().put("requestId",pending.id),expected);
        if(reply.status==409){
            JSONObject envelope=reply.json();if(!"deletion_request_changed".equals(envelope.optString("error"))||envelope.optJSONObject("latest")==null)throw new Failure("invalid_response",409);
            throw new DeletionChanged(parseDeletion(envelope.getJSONObject("latest"),expected));
        }
        if(parseDeletion(success(reply),expected)!=null)throw new Failure("invalid_response",0);
    }
    private MemberTransport.Response call(String method,String path,JSONObject data,Session auth)throws IOException{
        return api.execute(method,path,data==null?null:data.toString().getBytes(StandardCharsets.UTF_8),auth==null?null:auth.token,null);
    }
    private static JSONObject success(MemberTransport.Response reply)throws Exception{
        if(reply.status<200||reply.status>=300)throw failure(reply);return reply.json();
    }
    private static Failure failure(MemberTransport.Response response){
        String code="http_error";try{String raw=response.json().optString("error","");if(raw.matches("[a-z_]{1,45}"))code=raw;}catch(Exception ignored){}
        return new Failure(code,response.status);
    }
    private static Profile parseProfile(JSONObject json,Instant now)throws Exception{
        long revision=json.getLong("revision");boolean review=json.optBoolean("occupationNeedsReview",false);
        Fields fields=Fields.parse(json.getJSONObject("profile")).validate(now);
        if(json.getInt("version")!=1||revision<0||review&&fields.occupation!=null)throw new Failure("invalid_response",0);
        return new Profile(revision,fields,review);
    }
    private static Pending parseDeletion(JSONObject json,Session binding)throws Exception{
        if(json.getInt("version")!=1)throw new Failure("invalid_response",0);
        String status=json.getString("status");
        if("none".equals(status)){
            if(!json.isNull("requestId")||!json.isNull("requestedAt")||!json.isNull("scheduledFor"))throw new Failure("invalid_response",0);return null;
        }
        if(!"pending".equals(status))throw new Failure("invalid_response",0);
        String id=json.getString("requestId");Instant requested=utc(json.getString("requestedAt")),cancelBy=utc(json.getString("scheduledFor"));
        if(!opaqueId(id)||!cancelBy.isAfter(requested))throw new Failure("invalid_response",0);
        return new Pending(id,requested,cancelBy,binding);
    }
    private static boolean opaqueId(String id){return id.length()<=128&&MemberTransport.safeBearer(id);}
    private static Instant utc(String value)throws IOException{
        try{if(!value.endsWith("Z")&&!value.endsWith("+00:00"))throw new IllegalArgumentException();return Instant.parse(value);}
        catch(IllegalArgumentException|java.time.DateTimeException invalid){throw new Failure("invalid_response",0);}
    }
    private static final class Proof {
        final String subject,label;Proof(String subject,String label){this.subject=subject;this.label=label;}
    }
    private static Proof inspect(String token,String audience,String nonce,Instant now)throws Exception{
        // This is a consistency check only. Identity isn't accepted until the server verifies this exact proof.
        if(token==null||token.length()>16_384||!token.matches("[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+"))throw new Failure("invalid_proof",0);
        JSONObject claim=new JSONObject(new String(Base64.getUrlDecoder().decode(token.split("\\.")[1]),StandardCharsets.UTF_8));
        String subject=claim.optString("sub",""),issuer=claim.optString("iss","");Object aud=claim.opt("aud");boolean matched=audience.equals(aud);
        if(aud instanceof JSONArray)for(int i=0;i<((JSONArray)aud).length();i++)matched|=audience.equals(((JSONArray)aud).optString(i,""));
        if(!matched||!nonce.equals(claim.optString("nonce",""))||!subject.matches("[A-Za-z0-9_-]{1,255}")
            ||!(issuer.equals("accounts.google.com")||issuer.equals("https://accounts.google.com"))||claim.optLong("exp",0)<=now.getEpochSecond())throw new Failure("invalid_proof",0);
        String label=claim.optString("email","");
        if(label.isEmpty())label=claim.optString("name","");
        label=label.replaceAll("[\\p{Cntrl}\\u2028\\u2029]","");
        if(label.length()>180)label=label.substring(0,180);
        return new Proof(subject,label.isEmpty()?"Google 帳號":label);
    }
}
