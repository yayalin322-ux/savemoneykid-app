package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=33)
public class MemberRepositoryTest {
    static final Instant NOW=Instant.parse("2026-12-18T16:00:00Z");
    static final String AUDIENCE="12345678-synthetic.apps.googleusercontent.com";
    static final String NONCE="fixture_Nonce123456";
    static String proof(String subject,String nonce,String audience)throws Exception{
        JSONObject json=new JSONObject().put("iss","https://accounts.google.com").put("sub",subject).put("aud",audience).put("nonce",nonce)
            .put("exp",NOW.plusSeconds(900).getEpochSecond()).put("email","name@example.com");
        return "aGVhZA."+Base64.getUrlEncoder().withoutPadding().encodeToString(json.toString().getBytes(StandardCharsets.UTF_8))+".c3ludGhldGlj";
    }
    static MemberTransport.Response challenge(){return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"challengeId\":\"challenge-fixture\",\"nonce\":\""+NONCE+"\",\"expiresAt\":\""+NOW.plusSeconds(120)+"\"}");}
    static MemberTransport.Response session(){return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"tokenType\":\"Bearer\",\"accessToken\":\"synthetic-session\",\"expiresAt\":\""+NOW.plusSeconds(900)+"\"}");}
    static MemberRepository.Session sign(MemberRepository member)throws Exception{
        MemberRepository.Attempt flow=member.begin(false);
        return member.finish(flow,member.challenge(flow),proof("fixture_subject",NONCE,AUDIENCE));
    }
    @Test public void reauthNeverExchangesProofFromADifferentAccountOrWrongNonce()throws Exception{
        int[] exchanges={0};
        MemberRepository member=new MemberRepository(AUDIENCE,(method,path,body,bearer,key)->{
            if(MemberRepository.CHALLENGE.equals(path))return challenge();
            if(MemberRepository.EXCHANGE.equals(path)){exchanges[0]++;return session();}
            throw new AssertionError(path);
        },()->NOW);
        MemberRepository.Session signed=sign(member);assertEquals("fixture_subject",signed.subject);assertEquals(1,exchanges[0]);
        MemberRepository.Attempt reauth=member.begin(true);MemberRepository.Challenge challenge=member.challenge(reauth);
        MemberRepository.Failure mismatch=assertThrows(MemberRepository.Failure.class,()->member.finish(reauth,challenge,proof("someone_else",NONCE,AUDIENCE)));
        assertEquals("account_mismatch",mismatch.code);assertEquals(1,exchanges[0]);member.abandon(reauth);
        MemberRepository.Attempt fresh=member.begin(true);MemberRepository.Challenge next=member.challenge(fresh);
        assertThrows(MemberRepository.Failure.class,()->member.finish(fresh,next,proof("fixture_subject","a_different_nonce",AUDIENCE)));
        assertEquals(1,exchanges[0]);assertSame(signed,member.current());
    }
    @Test public void explicitSaveAllowsOnlyOptionalFieldsAndNeverReplaysConflicts()throws Exception{
        int[] puts={0};
        String previous="{\"version\":1,\"revision\":4,\"profile\":{\"gender\":null,\"birthDate\":\"2000-02-29\",\"occupation\":null}}";
        String latest="{\"version\":1,\"revision\":5,\"profile\":{\"gender\":\"test\",\"birthDate\":\"2000-02-29\",\"occupation\":null}}";
        MemberRepository member=new MemberRepository(AUDIENCE,(method,path,body,bearer,key)->{
            if(MemberRepository.CHALLENGE.equals(path))return challenge();if(MemberRepository.EXCHANGE.equals(path))return session();
            assertEquals("synthetic-session",bearer);assertNull(key);
            if("GET".equals(method))return FeedbackRepositoryTest.fixture(200,previous);
            puts[0]++;String text=new String(body,StandardCharsets.UTF_8);assertFalse(text.contains("receipt"));assertFalse(text.contains("email"));
            return FeedbackRepositoryTest.fixture(409,"{\"error\":\"revision_conflict\",\"latest\":"+latest+"}");
        },()->NOW);
        MemberRepository.Session signed=sign(member);MemberRepository.Profile base=member.profile(signed);
        MemberRepository.Fields draft=new MemberRepository.Fields("自己填的測試文字", "2000-02-29", "student");
        MemberRepository.ProfileConflict problem=assertThrows(MemberRepository.ProfileConflict.class,()->member.save(signed,base.revision,draft,false));
        assertEquals(1,puts[0]);
        MemberRepository.Merge resolution=MemberRepository.merge(base,draft,problem.latest);
        assertTrue(resolution.overlapping.contains(0));assertEquals("test",resolution.keepingServer.gender);assertEquals("student",resolution.keepingServer.occupation);
        assertEquals(draft.gender,resolution.keepingEdits.gender);
        assertThrows(MemberRepository.Failure.class,()->member.save(signed,base.revision,new MemberRepository.Fields(null,"2025-02-29",null),false));
        assertEquals(1,puts[0]);
    }
    @Test public void cancellationRequiresTheExactLiveSessionAndRequestId()throws Exception{
        int[] changes={0};
        String pending="{\"version\":1,\"status\":\"pending\",\"requestId\":\"request-fixture\",\"requestedAt\":\""+NOW+"\",\"scheduledFor\":\""+NOW.plusSeconds(86400*30L)+"\"}";
        MemberRepository member=new MemberRepository(AUDIENCE,(method,path,body,bearer,key)->{
            if(MemberRepository.CHALLENGE.equals(path))return challenge();if(MemberRepository.EXCHANGE.equals(path))return session();
            assertSame(null,key);assertEquals("synthetic-session",bearer);
            if("POST".equals(method)){assertEquals("{\"confirm\":true}",new String(body,StandardCharsets.UTF_8));changes[0]++;return FeedbackRepositoryTest.fixture(201,pending);}
            if("DELETE".equals(method)){assertEquals("{\"requestId\":\"request-fixture\"}",new String(body,StandardCharsets.UTF_8));changes[0]++;return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"none\"}");}
            return FeedbackRepositoryTest.fixture(200,pending);
        },()->NOW);
        MemberRepository.Session signed=sign(member);MemberRepository.Pending requested=member.requestDeletion(signed);assertTrue(requested.canCancel(NOW));
        member.cancel(signed,requested);assertEquals(2,changes[0]);
        member.signOut();MemberRepository.Session next=sign(member);
        assertThrows(MemberRepository.Failure.class,()->member.cancel(next,requested));assertEquals(2,changes[0]);
    }
    static MemberTransport.Response reviewSession(String subject,String token,Instant now){
        return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"tokenType\":\"Bearer\",\"subject\":\""+subject+"\",\"accessToken\":\""+token+"\",\"expiresAt\":\""+now.plusSeconds(900)+"\"}");
    }
    @Test public void reviewSessionUsesOnlyReviewApisAndRotatesSameSubjectForDeletion()throws Exception{
        int[] exchanges={0}; boolean[] pending={false};
        MemberRepository repo=new MemberRepository(AUDIENCE,(method,path,body,bearer,key)->{
            assertNull(key);
            if(path.equals(MemberRepository.REVIEW_SESSION)){
                if("DELETE".equals(method)){assertEquals("review-fresh",bearer);return FeedbackRepositoryTest.fixture(204,"");}
                assertEquals("{\"version\":1,\"username\":\"fixture-review\",\"password\":\"fixture-not-real\"}",new String(body,StandardCharsets.UTF_8));
                if(exchanges[0]++==0){assertNull(bearer);return reviewSession("test-only","review-initial",NOW);}
                assertEquals("review-initial",bearer);return reviewSession("test-only","review-fresh",NOW);
            }
            if(path.equals(MemberRepository.REVIEW_PROFILE)){
                assertEquals("review-initial",bearer);
                return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"revision\":"+("PUT".equals(method)?1:0)+",\"profile\":{\"gender\":null,\"birthDate\":null,\"occupation\":null}}");
            }
            if(path.equals(MemberRepository.REVIEW_DELETION)){
                if("POST".equals(method)&&"review-initial".equals(bearer))return FeedbackRepositoryTest.fixture(403,"{\"error\":\"reauth_required\"}");
                assertEquals("review-fresh",bearer);
                if("POST".equals(method))pending[0]=true;
                if("DELETE".equals(method))pending[0]=false;
                if(pending[0])return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"pending\",\"requestId\":\"test-delete\",\"requestedAt\":\""+NOW+"\",\"scheduledFor\":\""+NOW.plusSeconds(86400L*30)+"\"}");
                return FeedbackRepositoryTest.fixture(200,"{\"version\":1,\"status\":\"none\"}");
            }
            throw new AssertionError(path);
        },()->NOW);
        MemberRepository.Attempt first=repo.beginReview(false);
        assertThrows(MemberRepository.Failure.class,()->repo.challenge(first));
        MemberRepository.Session initial=repo.finishReview(first,"fixture-review","fixture-not-real");
        assertTrue(initial.review);assertEquals("review:test-only",initial.subject);
        assertThrows(MemberRepository.Failure.class,()->repo.begin(true));
        assertEquals(0,repo.profile(initial).revision);
        assertEquals(1,repo.save(initial,0,new MemberRepository.Fields(null,null,null),false).revision);
        assertEquals("reauth_required",assertThrows(MemberRepository.Failure.class,()->repo.requestDeletion(initial)).code);
        MemberRepository.Session fresh=repo.finishReview(repo.beginReview(true),"fixture-review","fixture-not-real");
        assertEquals(initial.subject,fresh.subject);assertThrows(MemberRepository.Failure.class,()->repo.profile(initial));
        assertEquals("test-delete",repo.requestDeletion(fresh).id);assertTrue(pending[0]);
        repo.cancel(fresh,repo.deletion(fresh));assertNull(repo.deletion(fresh));
        repo.revoke(repo.signOut());assertNull(repo.current());assertEquals(2,exchanges[0]);
    }
    @Test public void reviewRejectsWrongReauthSubjectAndNeverMovesToRealAccountApis()throws Exception{
        int[] exchanges={0},revokes={0};
        MemberRepository repo=new MemberRepository(AUDIENCE,(method,path,body,bearer,key)->{
            assertEquals(MemberRepository.REVIEW_SESSION,path);
            if("DELETE".equals(method)){assertEquals("mismatched-token",bearer);revokes[0]++;return FeedbackRepositoryTest.fixture(204,"");}
            return exchanges[0]++==0?reviewSession("first-demo","first-token",NOW):reviewSession("wrong-demo","mismatched-token",NOW);
        },()->NOW);
        MemberRepository.Attempt attempt=repo.beginReview(false);
        assertThrows(MemberRepository.Failure.class,()->repo.finishReview(attempt,"fixture-review","x\ny"));repo.abandon(attempt);assertEquals(0,exchanges[0]);
        MemberRepository.Session original=repo.finishReview(repo.beginReview(false),"fixture-review","fixture-not-real");
        assertEquals("review_identity_changed",assertThrows(MemberRepository.Failure.class,()->repo.finishReview(repo.beginReview(true),"fixture-review","fixture-not-real")).code);
        assertSame(original,repo.current());assertEquals(1,revokes[0]);
        assertFalse(MemberTransport.allowed("GET",MemberRepository.REVIEW_SESSION));assertFalse(MemberTransport.allowed("POST",MemberRepository.REVIEW_PROFILE));
        assertFalse(MemberTransport.allowed("GET","/api/account/review/profile/other"));
    }

}
