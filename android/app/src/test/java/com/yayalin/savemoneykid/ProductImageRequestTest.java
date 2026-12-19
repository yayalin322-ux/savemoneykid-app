package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URL;
import java.net.URLDecoder;
import java.security.cert.Certificate;
import javax.net.ssl.HttpsURLConnection;
import org.junit.Test;

public class ProductImageRequestTest {
    @Test public void canonicalRequestUsesOnlyTheExactFirstPartyEndpoint()throws Exception{
        for(String original:new String[]{"https://coupangcdn.com/image/product/example.webp",
            "https://thumbnail7.coupangcdn.com/image/product/example%23a.jpg",
            "https://ads-partners.tw.coupang.com/image1/product/example.png"}){
            URL result=ProductImageRequest.forSource(original);assertNotNull(original,result);
            assertEquals("https",result.getProtocol());assertEquals("savemoneykid.yayalin.com",result.getHost());
            assertEquals("/api/public/product-image",result.getPath());assertEquals(-1,result.getPort());
            assertEquals(original,URLDecoder.decode(result.getQuery().substring(4),"UTF-8"));
        }
    }
    @Test public void malformedOrUnlistedCatalogValuesProduceNoNetworkDestination(){
        for(String source:new String[]{null,"","http://coupangcdn.com/image/a.jpg","https://coupangcdn.com.evil.test/image/a.jpg",
            "https://badcoupangcdn.com/image/a.jpg","https://coupang.com/image1/a.jpg","https://untrusted.example/image/a.jpg",
            "https://thumbnail7.coupangcdn.com@evil.test/image/a.jpg","https://member@coupangcdn.com/image/a.jpg",
            "https://coupangcdn.com:444/image/a.jpg","https://coupangcdn.com/image/a.jpg#fragment","https://coupangcdn.com/image/a.jpg?user=1",
            "https://coupangcdn.com/image/../a.jpg","https://coupangcdn.com/image/%2e%2e/a.jpg","https://coupangcdn.com/image/a%2fb.jpg",
            "https://ads-partners.tw.coupang.com/image/a.jpg","https://coupangcdn.com/image1/a.jpg","https://coupangcdn.com/image/"})
            assertNull(source,ProductImageRequest.forSource(source));
    }
    @Test public void refusesRedirectFailureAndNonRasterWithoutOpeningResponseBody()throws Exception{
        URL proxy=ProductImageRequest.forSource("https://coupangcdn.com/image/a.jpg");
        for(int code:new int[]{301,302,307,308,404,503}){
            Connection fixture=new Connection(proxy,code,"image/jpeg",new byte[]{1,2});
            assertThrows(IOException.class,()->ProductImageRequest.fetch(proxy,u->fixture));
            assertFalse(fixture.getInstanceFollowRedirects());assertFalse(fixture.bodyOpened);assertTrue(fixture.closed);
        }
        for(String contentType:new String[]{null,"text/html","application/octet-stream","image/svg+xml"}){
            Connection fixture=new Connection(proxy,200,contentType,new byte[]{1,2});
            assertThrows(IOException.class,()->ProductImageRequest.fetch(proxy,u->fixture));assertFalse(fixture.bodyOpened);assertTrue(fixture.closed);
        }
        URL direct=new URL("https://coupangcdn.com/image/a.jpg");
        assertThrows(IOException.class,()->ProductImageRequest.fetch(direct,u->{throw new AssertionError("direct request attempted");}));
        URL wrongPath=new URL("https://savemoneykid.yayalin.com/account?url=oops");
        assertThrows(IOException.class,()->ProductImageRequest.fetch(wrongPath,u->{throw new AssertionError("non-image path attempted");}));
    }
    @Test public void checksDeclaredAndStreamedLimitsAndSendsOnlyAnImageAcceptHeader()throws Exception{
        URL proxy=ProductImageRequest.forSource("https://coupangcdn.com/image/a.webp");
        Connection small=new Connection(proxy,200,"image/webp",new byte[]{1,2,3});
        assertArrayEquals(new byte[]{1,2,3},ProductImageRequest.fetch(proxy,u->small));
        assertFalse(small.getInstanceFollowRedirects());assertTrue(small.closed);assertTrue(small.bodyOpened);
        assertEquals(1,small.getRequestProperties().size());assertTrue(small.getRequestProperty("Accept").contains("image/webp"));
        Connection oversized=new Connection(proxy,200,"image/jpeg",new byte[3_000_001]);
        assertThrows(IOException.class,()->ProductImageRequest.fetch(proxy,u->oversized));assertFalse(oversized.bodyOpened);
        oversized.streamLength=-1;
        assertThrows(IOException.class,()->ProductImageRequest.fetch(proxy,u->oversized));assertTrue(oversized.bodyOpened);
    }
    private static final class Connection extends HttpsURLConnection {
        private final int code;private final String mime;private final byte[] body;
        boolean bodyOpened,closed;long streamLength;
        Connection(URL url,int code,String mime,byte[] body){super(url);this.code=code;this.mime=mime;this.body=body;streamLength=body.length;}
        @Override public int getResponseCode(){return code;}
        @Override public String getContentType(){return mime;}
        @Override public long getContentLengthLong(){return streamLength;}
        @Override public InputStream getInputStream(){bodyOpened=true;return new ByteArrayInputStream(body);}
        @Override public String getHeaderField(String name){return "Location".equalsIgnoreCase(name)?"https://coupangcdn.com/image/redirect.jpg":null;}
        @Override public void disconnect(){closed=true;}
        @Override public boolean usingProxy(){return false;}
        @Override public void connect(){}
        @Override public String getCipherSuite(){return "fixture";}
        @Override public Certificate[] getLocalCertificates(){return null;}
        @Override public Certificate[] getServerCertificates(){return null;}
    }
}
