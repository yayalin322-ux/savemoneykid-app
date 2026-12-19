package com.yayalin.savemoneykid;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import javax.net.ssl.HttpsURLConnection;

/** Exact native API routes. Never follows a redirect with account proof or report credentials. */
final class MemberTransport {
    private static final String ORIGIN="https://savemoneykid.yayalin.com";
    static final int MAX_JSON=256*1024;
    interface Call {
        Response execute(String method,String path,byte[] data,String bearer,String idempotency)throws IOException;
    }
    static final class Response {
        final int status;final byte[] body;
        Response(int status,byte[] body){this.status=status;this.body=body;}
        org.json.JSONObject json()throws org.json.JSONException{return new org.json.JSONObject(new String(body,StandardCharsets.UTF_8));}
    }
    static boolean allowed(String method,String path){
        switch(path){
            case "/api/account/native/challenge":return method.equals("POST");
            case "/api/account/review/session":
            case "/api/account/native/session":return method.equals("POST")||method.equals("DELETE");
            case "/api/account/review/profile":
            case "/api/account/profile":return method.equals("GET")||method.equals("PUT");
            case "/api/account/review/deletion":
            case "/api/account/deletion":return method.equals("GET")||method.equals("POST")||method.equals("DELETE");
            case "/api/feedback":return method.equals("POST");
            default:return method.equals("GET")&&path.matches("/api/feedback/[A-Za-z0-9_-]{1,128}");
        }
    }
    static boolean safeBearer(String token){
        if(token==null||token.length()<1||token.length()>4096)return false;
        for(int i=0;i<token.length();i++)if(token.charAt(i)<0x21||token.charAt(i)>0x7e)return false;
        return true;
    }
    static Response send(String method,String path,byte[] data,String bearer,String idempotency)throws IOException{
        if(path==null||method==null||!allowed(method,path)||data!=null&&data.length>MAX_JSON||bearer!=null&&!safeBearer(bearer)
            ||idempotency!=null&&(!path.equals("/api/feedback")||!idempotency.matches("[A-Za-z0-9_-]{10,128}")))throw new IOException("Invalid native API request");
        HttpsURLConnection conn=(HttpsURLConnection)new URL(ORIGIN+path).openConnection();
        try{
            conn.setInstanceFollowRedirects(false);conn.setConnectTimeout(12_000);conn.setReadTimeout(16_000);
            conn.setUseCaches(false);conn.setRequestMethod(method);conn.setRequestProperty("Accept","application/json");
            if(bearer!=null)conn.setRequestProperty("Authorization","Bearer "+bearer);
            if(idempotency!=null)conn.setRequestProperty("Idempotency-Key",idempotency);
            if(data!=null){conn.setDoOutput(true);conn.setFixedLengthStreamingMode(data.length);conn.setRequestProperty("Content-Type","application/json; charset=utf-8");try(OutputStream out=conn.getOutputStream()){out.write(data);}}
            int status=conn.getResponseCode();
            if(status>=300&&status<400)throw new IOException("Unexpected native API redirect");
            try(InputStream stream=status>=400?conn.getErrorStream():conn.getInputStream()){
                if(stream==null)return new Response(status,new byte[0]);
                ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] buffer=new byte[8192];int n;
                while((n=stream.read(buffer))!=-1){if(out.size()+n>MAX_JSON)throw new IOException("Native API response exceeded its limit");out.write(buffer,0,n);}
                return new Response(status,out.toByteArray());
            }
        }finally{conn.disconnect();}
    }
}
