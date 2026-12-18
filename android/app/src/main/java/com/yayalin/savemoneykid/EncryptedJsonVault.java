package com.yayalin.savemoneykid;

import android.content.Context;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.AtomicFile;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import org.json.JSONObject;

/** Device-only private storage. An unreadable record is not silently replaced. */
final class EncryptedJsonVault implements FeedbackRepository.Storage {
    private static final int MAX=512*1024, NONCE=12;
    private final AtomicFile file;
    private final String alias;
    private final byte[] aad;
    EncryptedJsonVault(Context context,String purpose){
        file=new AtomicFile(new File(context.getNoBackupFilesDir(),purpose+".sealed"));
        alias="smk-private-"+purpose;aad=(context.getPackageName()+":"+purpose+":v1").getBytes(StandardCharsets.UTF_8);
    }
    @Override public synchronized JSONObject read()throws Exception{
        File target=file.getBaseFile();
        if(!target.exists()&&!new File(target.getPath()+".bak").exists())return new JSONObject();
        if(target.length()>MAX)throw new IOException("Encrypted record is too large");
        byte[] encrypted=file.readFully();
        if(encrypted.length>MAX)throw new IOException("Encrypted record is too large");
        byte[] plain=decode(key(false),encrypted,aad);
        try{return new JSONObject(new String(plain,StandardCharsets.UTF_8));}finally{Arrays.fill(plain,(byte)0);}
    }
    @Override public synchronized void write(JSONObject object)throws Exception{
        byte[] plain=object.toString().getBytes(StandardCharsets.UTF_8);byte[] encoded;
        try{encoded=encode(key(true),plain,aad);}finally{Arrays.fill(plain,(byte)0);}
        FileOutputStream access=null;
        try{access=file.startWrite();access.write(encoded);file.finishWrite(access);}
        catch(IOException fail){if(access!=null)file.failWrite(access);throw fail;}
    }
    private SecretKey key(boolean generate)throws Exception{
        KeyStore store=KeyStore.getInstance("AndroidKeyStore");store.load(null);
        SecretKey current=(SecretKey)store.getKey(alias,null);
        if(current!=null)return current;
        if(!generate)throw new IOException("No key available for this device record");
        KeyGenerator keys=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        keys.init(new KeyGenParameterSpec.Builder(alias,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setKeySize(256).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setRandomizedEncryptionRequired(true).build());
        return keys.generateKey();
    }
    static byte[] encode(SecretKey key,byte[] plain,byte[] aad)throws Exception{
        if(plain.length>MAX-64)throw new IOException("Private record is too large");
        Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");cipher.init(Cipher.ENCRYPT_MODE,key);cipher.updateAAD(aad);
        byte[] iv=cipher.getIV(), protectedText=cipher.doFinal(plain);
        if(iv.length!=NONCE)throw new IOException("Unexpected encryption nonce length");
        byte[] result=new byte[1+NONCE+protectedText.length];result[0]=1;
        System.arraycopy(iv,0,result,1,NONCE);System.arraycopy(protectedText,0,result,1+NONCE,protectedText.length);
        return result;
    }
    static byte[] decode(SecretKey key,byte[] encoded,byte[] aad)throws Exception{
        if(encoded.length<1+NONCE+16||encoded[0]!=1)throw new IOException("Invalid encrypted record");
        Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE,key,new GCMParameterSpec(128,encoded,1,NONCE));cipher.updateAAD(aad);
        return cipher.doFinal(encoded,1+NONCE,encoded.length-1-NONCE);
    }
}
