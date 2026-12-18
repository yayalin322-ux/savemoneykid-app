package com.yayalin.savemoneykid;

import android.app.Activity;
import android.content.Context;
import android.os.CancellationSignal;
import androidx.core.content.ContextCompat;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

/** Asks Android to select a Google credential for the approved Web OAuth audience. */
class GoogleAccountPicker {
    interface Callback {void finish(String token,String outcome);}
    void request(Activity activity,String webClientId,String nonce,CancellationSignal cancel,Callback callback){
        try{
            CredentialManager manager=CredentialManager.create(activity);
            GetSignInWithGoogleOption option=new GetSignInWithGoogleOption.Builder(webClientId).setNonce(nonce).build();
            GetCredentialRequest request=new GetCredentialRequest.Builder().addCredentialOption(option).build();
            manager.getCredentialAsync(activity,request,cancel,ContextCompat.getMainExecutor(activity),new CredentialManagerCallback<GetCredentialResponse,GetCredentialException>(){
                @Override public void onResult(GetCredentialResponse result){
                    try{
                        Credential data=result.getCredential();
                        if(!(data instanceof CustomCredential)||!(GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(data.getType())
                            ||GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_SIWG_CREDENTIAL.equals(data.getType()))){callback.finish(null,"wrong_credential");return;}
                        callback.finish(GoogleIdTokenCredential.createFrom(data.getData()).getIdToken(),null);
                    }catch(RuntimeException ignored){callback.finish(null,"wrong_credential");}
                }
                @Override public void onError(GetCredentialException failure){
                    callback.finish(null,failure instanceof GetCredentialCancellationException?"cancelled":failure instanceof NoCredentialException?"no_account":"google_unavailable");
                }
            });
        }catch(RuntimeException ignored){callback.finish(null,"google_unavailable");}
    }
    void clear(Context context){
        try{CredentialManager.create(context).clearCredentialStateAsync(new ClearCredentialStateRequest(),null,ContextCompat.getMainExecutor(context),new CredentialManagerCallback<Void,ClearCredentialException>(){
            @Override public void onResult(Void ignored){}
            @Override public void onError(ClearCredentialException ignored){}
        });}catch(RuntimeException ignored){}
    }
}
