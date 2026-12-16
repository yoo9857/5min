// 게임 안 Google 로그인 (Android Credential Manager): 게임 위에 계정 고르기 창 → ID 토큰 → GDScript 의 SignIn 이 서버(/v1/account/link)로.
// 토큰이 맞는지는 서버가 Google 공개 키로 확인한다 (server/src/identity.ts). nonce 는 서버가 준 일회용 값을 그대로 넣는다.
// 순서 (상위 게임처럼 되도록 창을 덜 띄운다):
//   1. 이 게임에 전에 로그인한 Google 계정 → 창 없이 바로 (앱을 다시 깐 사람 · 새 폰에 같은 계정)
//   2. 없으면 이 기기의 Google 계정 목록 창
//   3. 기기에 Google 계정이 하나도 없으면 'Google 로 로그인' 창 (계정 추가 가능)
package kr.signpost.fivemin.signin;

import android.app.Activity;
import android.os.CancellationSignal;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.core.content.ContextCompat;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CredentialOption;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

public class FiveSignIn extends GodotPlugin {
    private static final String TAG = "FiveSignIn";
    /** google_done(token, error): error = "" | cancelled | login_unavailable (SignIn.gd 의 ERR_* 와 같게) */
    private static final String DONE = "google_done";
    private static final String CANCELLED = "cancelled";
    private static final String UNAVAILABLE = "login_unavailable";

    private boolean busy = false;

    public FiveSignIn(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "FiveSignIn";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo(DONE, String.class, String.class));
        return signals;
    }

    /** 이 기기에서 창을 띄울 수 있나 (Play 서비스가 없는 기기도 Credential Manager 가 알아서 실패를 준다 → 웹 로그인으로) */
    @UsedByGodot
    public boolean available() {
        return getActivity() != null;
    }

    /** serverClientId = Google 웹 클라이언트 id (토큰의 aud), nonce = 서버가 준 일회용 값 → google_done 신호 */
    @UsedByGodot
    public void google(String serverClientId, String nonce) {
        Activity activity = getActivity();
        if (activity == null || busy) {
            emitSignal(DONE, "", UNAVAILABLE);
            return;
        }
        busy = true;
        request(activity, serverClientId, nonce, 1);
    }

    private static CredentialOption option(String serverClientId, String nonce, int step) {
        if (step == 3) {
            return new GetSignInWithGoogleOption.Builder(serverClientId).setNonce(nonce).build();
        }
        return new GetGoogleIdOption.Builder()
                .setFilterByAuthorizedAccounts(step == 1)
                .setAutoSelectEnabled(step == 1)
                .setServerClientId(serverClientId)
                .setNonce(nonce)
                .build();
    }

    private void request(Activity activity, String serverClientId, String nonce, int step) {
        CredentialOption option = option(serverClientId, nonce, step);
        GetCredentialRequest request = new GetCredentialRequest.Builder().addCredentialOption(option).build();
        CredentialManager.create(activity).getCredentialAsync(activity, request, new CancellationSignal(), ContextCompat.getMainExecutor(activity),
                new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                    @Override
                    public void onResult(GetCredentialResponse response) {
                        finish(tokenOf(response.getCredential()), "");
                    }

                    @Override
                    public void onError(@NonNull GetCredentialException e) {
                        if (step < 3 && e instanceof NoCredentialException) {
                            request(activity, serverClientId, nonce, step + 1);
                            return;
                        }
                        Log.w(TAG, "google sign-in: " + e.getType() + " " + e.getMessage());
                        finish("", e instanceof GetCredentialCancellationException ? CANCELLED : UNAVAILABLE);
                    }
                });
    }

    private static String tokenOf(Credential credential) {
        if (credential instanceof CustomCredential
                && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(credential.getType())) {
            try {
                return GoogleIdTokenCredential.createFrom(credential.getData()).getIdToken();
            } catch (Exception e) {
                Log.w(TAG, "bad google credential", e);
            }
        }
        return "";
    }

    private void finish(String token, String error) {
        busy = false;
        emitSignal(DONE, token, token.isEmpty() && error.isEmpty() ? UNAVAILABLE : error);
    }
}
