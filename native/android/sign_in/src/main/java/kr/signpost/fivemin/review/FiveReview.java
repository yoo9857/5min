// Google Play 인앱 리뷰 창 (ReviewPrompt.gd 가 부른다). 게임 위에 구글의 별점 · 리뷰 카드가 뜬다.
// 구글은 카드를 실제로 보였는지 · 사람이 리뷰를 썼는지 알려 주지 않는다 (창을 띄우는 횟수도 구글이 정한다) → review_done 은 "흐름이 오류 없이 끝났다" 뿐이다.
// 그래서 리뷰에 보상을 걸 수 없고, 걸어서도 안 된다 (Play 정책: 평점 · 리뷰의 대가로 보상 금지).
package kr.signpost.fivemin.review;

import android.app.Activity;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

public class FiveReview extends GodotPlugin {
    private static final String TAG = "FiveReview";
    /** review_done(ok): ok = 구글의 흐름이 오류 없이 끝났다 */
    private static final String DONE = "review_done";

    private boolean busy = false;

    public FiveReview(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "FiveReview";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo(DONE, Boolean.class));
        return signals;
    }

    @UsedByGodot
    public void request() {
        Activity activity = getActivity();
        if (activity == null) {
            emitSignal(DONE, false);
            return;
        }
        activity.runOnUiThread(() -> ask(activity));
    }

    private void ask(Activity activity) {
        if (busy) {
            return;
        }
        busy = true;
        ReviewManager manager = ReviewManagerFactory.create(activity);
        manager.requestReviewFlow().addOnCompleteListener(request -> {
            if (!request.isSuccessful() || activity.isFinishing() || activity.isDestroyed()) {
                Log.w(TAG, "review flow unavailable", request.getException());
                finish(false);
                return;
            }
            manager.launchReviewFlow(activity, request.getResult()).addOnCompleteListener(flow -> finish(flow.isSuccessful()));
        });
    }

    private void finish(boolean ok) {
        busy = false;
        emitSignal(DONE, ok);
    }
}
