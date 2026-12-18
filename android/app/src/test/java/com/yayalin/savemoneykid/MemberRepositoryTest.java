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
}
