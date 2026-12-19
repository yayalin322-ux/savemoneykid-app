package com.yayalin.savemoneykid;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.URL;
import java.net.URLEncoder;
import java.util.Locale;
import javax.net.ssl.HttpsURLConnection;

/** One fixed HTTPS destination for automatic product images. Never follows redirects. */
final class ProductImageRequest {
    private static final String HOST="savemoneykid.yayalin.com";
    private static final String PATH="/api/public/product-image";
    private static final int MAX_BYTES=3_000_000;
    interface Connect { HttpsURLConnection open(URL target)throws IOException; }
    private ProductImageRequest(){}

    /** A feed value may identify an upstream, but may never choose the app's network destination. */
    static URL forSource(String source){
        if(source==null||source.isEmpty()||source.length()>2048)return null;
        try{
            URI upstream=URI.create(source);
            String host=upstream.getHost(),path=upstream.getRawPath();
            if(!"https".equals(upstream.getScheme())||host==null||path==null||upstream.getRawUserInfo()!=null
                ||upstream.getPort()!=-1||upstream.getRawQuery()!=null||upstream.getRawFragment()!=null
                ||!path.equals(upstream.normalize().getRawPath())||path.toLowerCase(Locale.ROOT).matches(".*%(?:00|2e|2f|5c).*"))return null;
            String lower=host.toLowerCase(Locale.ROOT);
            boolean cdn=("coupangcdn.com".equals(lower)||lower.endsWith(".coupangcdn.com"))&&path.startsWith("/image/")&&path.length()>7;
            boolean affiliate="ads-partners.tw.coupang.com".equals(lower)&&path.startsWith("/image1/")&&path.length()>8;
            if(!cdn&&!affiliate)return null;
            return new URL("https://"+HOST+PATH+"?url="+URLEncoder.encode(upstream.toASCIIString(),"UTF-8"));
        }catch(IllegalArgumentException|IOException invalid){return null;}
    }

    static byte[] fetch(URL target,Connect connector)throws IOException{
        if(!"https".equals(target.getProtocol())||!HOST.equals(target.getHost())||target.getPort()!=-1
            ||target.getUserInfo()!=null||target.getRef()!=null||!PATH.equals(target.getPath())
            ||target.getQuery()==null||!target.getQuery().matches("url=[A-Za-z0-9_.%+*~-]+"))throw new IOException("Invalid product image destination");
        HttpsURLConnection connection=connector.open(target);
        try{
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(8_000);connection.setReadTimeout(12_000);
            connection.setUseCaches(false);
            connection.setRequestProperty("Accept","image/avif,image/webp,image/png,image/jpeg,image/gif");
            int code=connection.getResponseCode();
            if(code!=200)throw new IOException("Product image unavailable");
            String type=connection.getContentType();
            if(type==null||!type.split(";",2)[0].trim().toLowerCase(Locale.ROOT).matches("image/(avif|webp|png|jpeg|gif)"))
                throw new IOException("Invalid product image type");
            long length=connection.getContentLengthLong();
            if(length>MAX_BYTES||length==0)throw new IOException("Invalid product image size");
            try(InputStream in=connection.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream()){
                byte[] buf=new byte[16_384];int n;
                while((n=in.read(buf))!=-1){
                    if(out.size()+n>MAX_BYTES)throw new IOException("Product image too large");
                    out.write(buf,0,n);
                }
                if(out.size()==0)throw new IOException("Empty product image");
                return out.toByteArray();
            }
        }finally{connection.disconnect();}
    }
}
