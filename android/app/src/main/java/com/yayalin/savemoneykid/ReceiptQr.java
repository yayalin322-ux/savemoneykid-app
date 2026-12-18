package com.yayalin.savemoneykid;

import java.math.BigDecimal;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.DateTimeException;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collections;
import java.util.List;

/** Taiwan printed domestic invoice data only. Does not follow links or store either raw code. */
final class ReceiptQr {
    private static final int LIMIT=8_192, MAX_AMOUNT=999_999_999;
    static final class Item {
        final String name; final int amount;
        Item(String name,int amount){this.name=name;this.amount=amount;}
    }
    static final class Code {
        final String text; final float x,y,w,h;
        Code(String text,float x,float y,float w,float h){this.text=text;this.x=x;this.y=y;this.w=w;this.h=h;}
    }
    final String number, localDuplicateId;
    final LocalDate date;
    final int total, expectedCount;
    final List<Item> items;
    final boolean complete;
    private ReceiptQr(String number, String seller, LocalDate date, int total, int expected, List<Item> items, boolean complete){
        this.number=number;this.date=date;this.total=total;this.expectedCount=expected;
        this.items=Collections.unmodifiableList(new ArrayList<>(items));this.complete=complete;
        // Local only: don't place an invoice number or seller identifier inside a future sync field.
        this.localDuplicateId=fingerprint(number+":"+date+":"+seller);
    }
    static ReceiptQr fromOneFrame(List<Code> codes) {
        Code left=null,right=null;
        for(Code code:codes){
            if(code.text==null)continue;
            if(code.text.startsWith("**")) {if(right!=null)throw invalid();right=code;continue;}
            boolean valid;
            try{parse(code.text,null);valid=true;}catch(IllegalArgumentException ignored){valid=false;}
            if(valid){if(left!=null)throw invalid();left=code;}
        }
        if(left==null||right==null)throw invalid();
        float size=Math.max(Math.max(left.w,left.h),Math.max(right.w,right.h));
        if(!Float.isFinite(size)||size<=0||!(right.x>left.x)||!Float.isFinite(left.y)||!Float.isFinite(right.y)
                ||Math.abs(left.y-right.y)>0.8f*size||right.x-left.x>4*size)throw invalid();
        return parse(left.text,right.text);
    }
    static ReceiptQr parse(String left,String right) {
        if(left==null || !sized(left) || left.length()<77 || (right!=null && (!sized(right)||!right.startsWith("**")))) throw invalid();
        for(int i=0;i<77;i++)if(left.charAt(i)>127)throw invalid();
        String number=left.substring(0,10), roc=left.substring(10,17), seller=left.substring(45,53);
        if(!number.matches("[A-Z]{2}[0-9]{8}")||!roc.matches("[0-9]{7}")||!left.substring(17,21).matches("[0-9]{4}")
           ||!left.substring(21,37).matches("[0-9A-Fa-f]{16}")||!left.substring(37,45).matches("[0-9]{8}")
           ||!seller.matches("[0-9]{8}")||seller.equals("00000000"))throw invalid();
        if(Base64.getDecoder().decode(left.substring(53,77)).length!=16)throw invalid();
        long wideTotal=Long.parseLong(left.substring(29,37),16);
        if(wideTotal<=0||wideTotal>MAX_AMOUNT)throw invalid();
        int total=(int)wideTotal;
        LocalDate date;
        try{
            int era=Integer.parseInt(roc.substring(0,3));if(era<1||era>300)throw invalid();
            date=LocalDate.of(1911+era,Integer.parseInt(roc.substring(3,5)),Integer.parseInt(roc.substring(5,7)));
        }catch(DateTimeException e){throw invalid();}
        String[] tail=left.substring(77).split(":",6);
        if(tail.length!=6||!tail[0].isEmpty()||tail[1].getBytes(StandardCharsets.UTF_8).length!=10
                ||!tail[2].matches("[0-9]{1,3}")||!tail[3].matches("[0-9]{1,3}")||!tail[4].matches("[0-2]"))throw invalid();
        int coded=Integer.parseInt(tail[2]),expected=Integer.parseInt(tail[3]);
        if(coded>expected)throw invalid();
        String layout=tail[5]+(right==null?"":right.substring(2));
        ArrayList<Item> items=new ArrayList<>(); long sum=0;
        if(tail[4].equals("2")){
            try{layout=StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(Base64.getDecoder().decode(layout))).toString();}
            catch(IllegalArgumentException|CharacterCodingException e){layout="";}
        }
        String[] fields=layout.split(":",-1);
        for(int n=0;n<coded&&3*n+2<fields.length;n++){
            int idx=3*n;String name=fields[idx].trim();
            if(name.isEmpty()||name.indexOf('\uFFFD')>=0||!fields[idx+1].matches("[0-9]*[.]?[0-9]+")||!fields[idx+2].matches("[0-9]*[.]?[0-9]+")
                    ||fields[idx+1].length()>15||fields[idx+2].length()>15)break;
            try{
                int amount=new BigDecimal(fields[idx+1]).multiply(new BigDecimal(fields[idx+2])).intValueExact();
                if(amount<=0||amount>MAX_AMOUNT)break;
                items.add(new Item(name,amount)); sum+=amount;
            }catch(ArithmeticException ignored){break;}
        }
        return new ReceiptQr(number,seller,date,total,expected,items,coded>0&&coded==expected&&items.size()==expected&&sum==total);
    }
    private static boolean sized(String value){return value.length()<=LIMIT&&value.getBytes(StandardCharsets.UTF_8).length<=LIMIT;}
    private static IllegalArgumentException invalid(){return new IllegalArgumentException("Unsupported invoice QR format");}
    private static String fingerprint(String input){
        try{return Base64.getUrlEncoder().withoutPadding().encodeToString(MessageDigest.getInstance("SHA-256").digest(input.getBytes(StandardCharsets.US_ASCII)));}
        catch(NoSuchAlgorithmException e){throw new IllegalStateException(e);}
    }
}
