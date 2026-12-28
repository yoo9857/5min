// Google Play 결제 (Play Billing). 아이폰의 addons/five_sign_in/ios/store.swift 와 같은 말을 쓴다: 게임(game/net/store_door.gd)이 부탁을 JSON 한 줄로 주고, 답도 JSON 한 줄씩 신호로 받는다.
// 구매는 우리 서버가 지급한 뒤에만 닫는다(finish): 그전까지 Play 가 켤 때마다 다시 내밀어 돈만 나가는 일이 없고, 사흘 안에 닫지 않으면 구글이 돈을 돌려준다.
// jws = 구매 번호(purchase token). 진짜인지는 서버가 구글에 묻는다 (server/src/google_play.ts).
package kr.signpost.fivemin.store;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClient.BillingResponseCode;
import com.android.billingclient.api.BillingClient.ProductType;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.play.agesignals.AgeSignalsAccessRequest;
import com.google.android.play.agesignals.AgeSignalsManager;
import com.google.android.play.agesignals.AgeSignalsManagerFactory;
import com.google.android.play.agesignals.AgeSignalsRequest;
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest;
import com.google.android.play.agesignals.model.AgeSignalsStatus;
import com.google.android.play.agesignals.model.ApplicableAgeFeature;

import com.google.android.gms.tasks.Tasks;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.function.Consumer;

public class FiveStore extends GodotPlugin {
    private static final String TAG = "FiveStore";
    private static final String SAID = "said";
    /** Play 가 이만큼 답하지 않으면 이을 수 없는 것으로 본다 */
    private static final long CONNECT_MS = 35000;

    private BillingClient client;
    private final List<Consumer<BillingResult>> waiting = new ArrayList<>();
    private boolean connecting = false;
    /** 몇 번째로 잇는 중인가 (지난번 것의 시간 초과가 이번 것을 끊지 않게) */
    private int attempt = 0;
    /** 한 번만 사는 상품: 닫아도 산 사람의 것으로 남는다 (consume 하지 않는다) */
    private final Set<String> kept = new HashSet<>();
    private boolean watching = false;
    /** 지금 결제 창을 띄운 상품 */
    private String buying = "";

    public FiveStore(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "FiveStore";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo(SAID, String.class));
    }

    @UsedByGodot
    public void ask(String line) {
        Activity activity = getActivity();
        if (activity != null) {
            activity.runOnUiThread(() -> {
                try {
                    handle(activity, new JSONObject(line));
                } catch (JSONException e) {
                    Log.e(TAG, "bad request", e);
                }
            });
        }
    }

    /** 앱이 꺼져 있거나 뒤에 있는 동안 승인된 결제(편의점 결제 · 보호자 승인)를 돌아왔을 때 찾는다 */
    @Override
    public void onMainResume() {
        if (watching) {
            offer();
        }
    }

    @Override
    public void onMainDestroy() {
        if (client != null) {
            client.endConnection();
            client = null;
        }
    }

    private void handle(Activity activity, JSONObject ask) throws JSONException {
        switch (ask.getString("op")) {
            case "products":
                products(strings(ask.getJSONArray("ids")));
                break;
            case "watch":
                kept.addAll(strings(ask.getJSONArray("kept")));
                watching = true;
                offer();
                break;
            case "buy":
                buy(activity, ask.getString("product"), ask.getString("account"));
                break;
            case "finish":
                finish(ask.getString("tx"), ask.getBoolean("keep"));
                break;
            case "restore":
                restore();
                break;
            case "age":
                age(activity);
                break;
            default:
                break;
        }
    }

    /** Play 에 이어진 뒤에 한다. 끊긴 뒤 다시 잇는 것은 라이브러리가 한다. 이을 수 없으면 그 까닭을 준다 */
    private void connected(Consumer<BillingResult> then) {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        if (client == null) {
            client = BillingClient.newBuilder(activity.getApplicationContext())
                    .setListener((result, purchases) -> onUi(() -> bought(result, purchases)))
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection()
                    .build();
        }
        if (client.isReady()) {
            then.accept(BillingResult.newBuilder().setResponseCode(BillingResponseCode.OK).build());
            return;
        }
        waiting.add(then);
        if (connecting) {
            return;
        }
        connecting = true;
        int mine = ++attempt;
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            if (mine == attempt) {
                linked(BillingResult.newBuilder().setResponseCode(BillingResponseCode.SERVICE_DISCONNECTED).build());
            }
        }, CONNECT_MS);
        client.startConnection(new BillingClientStateListener() {
            @Override
            public void onBillingSetupFinished(@NonNull BillingResult result) {
                onUi(() -> linked(result));
            }

            /** 잇는 도중에 Play 가 꺼지면 이것만 온다. 이어진 뒤에 끊긴 것은 라이브러리가 다시 잇는다 */
            @Override
            public void onBillingServiceDisconnected() {
                onUi(() -> linked(BillingResult.newBuilder().setResponseCode(BillingResponseCode.SERVICE_DISCONNECTED).build()));
            }
        });
    }

    /** 이어졌거나 잇지 못했다: 기다리던 것들에 답한다. 답이 없으면 사기 단추가 잠긴 채 남는다 */
    private void linked(BillingResult result) {
        if (!connecting) {
            return;
        }
        connecting = false;
        if (!ok(result)) {
            Log.w(TAG, "no store: " + result);
        }
        List<Consumer<BillingResult>> now = new ArrayList<>(waiting);
        waiting.clear();
        now.forEach(one -> one.accept(result));
    }

    private void look(List<String> ids, Consumer<List<ProductDetails>> then) {
        List<QueryProductDetailsParams.Product> wanted = new ArrayList<>();
        for (String id : ids) {
            wanted.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(ProductType.INAPP).build());
        }
        connected(link -> {
            if (!ok(link)) {
                then.accept(Collections.emptyList());
                return;
            }
            client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(wanted).build(), (result, found) -> onUi(() -> {
                if (!ok(result) || !found.getUnfetchedProductList().isEmpty()) {
                    Log.w(TAG, "products: " + result + " missing " + found.getUnfetchedProductList().size());
                }
                then.accept(found.getProductDetailsList());
            }));
        });
    }

    private void products(List<String> ids) {
        look(ids, found -> {
            JSONArray list = new JSONArray();
            for (ProductDetails one : found) {
                ProductDetails.OneTimePurchaseOfferDetails offer = one.getOneTimePurchaseOfferDetails();
                if (offer != null) {
                    list.put(line("product", one.getProductId(), "price", offer.getFormattedPrice()));
                }
            }
            say(line("op", "products", "list", list));
        });
    }

    private void buy(Activity activity, String product, String account) {
        look(Collections.singletonList(product), found -> {
            ProductDetails.OneTimePurchaseOfferDetails offer = found.isEmpty() ? null : found.get(0).getOneTimePurchaseOfferDetails();
            if (offer == null) {
                refuse(product, "unavailable");
                return;
            }
            BillingFlowParams.ProductDetailsParams.Builder item = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(found.get(0));
            if (offer.getOfferToken() != null) {
                item.setOfferToken(offer.getOfferToken());
            }
            buying = product;
            BillingResult shown = client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
                    .setProductDetailsParamsList(Collections.singletonList(item.build()))
                    .setObfuscatedAccountId(account)
                    .build());
            if (!ok(shown)) {
                bought(shown, null);
            }
        });
    }

    /** 결제 창의 답, 또는 게임이 켜져 있는 동안 다른 곳에서 끝난 결제 */
    private void bought(BillingResult result, List<Purchase> purchases) {
        String product = buying;
        boolean answered = product.isEmpty();
        if (ok(result) && purchases != null) {
            for (Purchase one : purchases) {
                boolean mine = !answered && one.getProducts().contains(product);
                boolean paid = one.getPurchaseState() == Purchase.PurchaseState.PURCHASED;
                if (mine) {
                    answered = true;
                    buying = "";
                }
                if (paid) {
                    say(deal(mine ? "bought" : "paid", one));
                } else if (mine) {
                    refuse(product, "pending");
                }
            }
        }
        // 결제 창이 떠 있는 동안 다른 결제(편의점 결제 등)가 승인된 것이면 창의 답을 더 기다린다
        if (answered || (ok(result) && purchases != null && !purchases.isEmpty())) {
            return;
        }
        buying = "";
        if (result.getResponseCode() == BillingResponseCode.ITEM_ALREADY_OWNED) {
            again(product);
            return;
        }
        Log.w(TAG, "buy " + product + ": " + result);
        refuse(product, result.getResponseCode() == BillingResponseCode.USER_CANCELED ? "cancelled"
                : result.getResponseCode() == BillingResponseCode.BILLING_UNAVAILABLE ? "unavailable" : "failed");
    }

    /** 이 구글 계정이 이미 산 것: 돈을 받지 않고 그때의 구매를 준다 (App Store 와 같게). 서버가 지급하거나 복원한다 */
    private void again(String product) {
        owned((error, list) -> {
            for (Purchase one : list) {
                if (one.getProducts().contains(product)) {
                    say(deal("bought", one));
                    return;
                }
            }
            refuse(product, "failed");
        });
    }

    /** 돈은 냈는데 아직 닫지 않은 것: 지급 전에 꺼졌거나, 나중에 승인됐거나, 다른 기기에서 샀다 */
    private void offer() {
        owned((error, list) -> {
            for (Purchase one : list) {
                if (!one.isAcknowledged() || Collections.disjoint(kept, one.getProducts())) {
                    say(deal("paid", one));
                }
            }
        });
    }

    private void restore() {
        owned((error, list) -> {
            JSONArray deals = new JSONArray();
            for (Purchase one : list) {
                deals.put(deal("", one));
            }
            say(line("op", "restored", "error", error, "list", deals));
        });
    }

    private interface Owned {
        void got(String error, List<Purchase> list);
    }

    private void owned(Owned then) {
        connected(link -> {
            if (!ok(link)) {
                then.got("failed", Collections.emptyList());
                return;
            }
            client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(ProductType.INAPP).build(), (result, all) -> onUi(() -> {
                List<Purchase> paid = new ArrayList<>();
                for (Purchase one : all) {
                    if (one.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
                        paid.add(one);
                    }
                }
                then.got(ok(result) ? "" : "failed", paid);
            }));
        });
    }

    /** 서버도 구글에 알린다. 폰에서도 알려야 이 폰의 Play 가 바로 알고 같은 것을 다시 팔 수 있다 */
    private void finish(String token, boolean keep) {
        connected(link -> {
            if (!ok(link)) {
                return;
            }
            if (keep) {
                client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build(), result -> Log.i(TAG, "acknowledge: " + result));
            } else {
                client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(), (result, same) -> Log.i(TAG, "consume: " + result));
            }
        });
    }

    /** 나이대를 확인하라는 법이 있는 곳(미국 텍사스 등)의 사람에게만 Play 가 알려 준다. 다른 곳에서는 묻지 않는다. 답은 폰을 떠나지 않는다 (game/net/age_band.gd) */
    private void age(Activity activity) {
        AgeSignalsManager signals = AgeSignalsManagerFactory.create(activity.getApplicationContext());
        signals.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build()).onSuccessTask(law -> {
            if (!law.features().contains(ApplicableAgeFeature.MANDATORY_SHARING)) {
                return Tasks.forResult(line("op", "age", "said", "none"));
            }
            return signals.requestAgeSignalsAccess(AgeSignalsAccessRequest.builder().setActivity(activity).build()).onSuccessTask(access -> {
                Integer status = access.ageSignalsStatus();
                if (status == null || status != AgeSignalsStatus.SHARED) {
                    return Tasks.forResult(line("op", "age", "said", "declined"));
                }
                return signals.checkAgeSignals(AgeSignalsRequest.builder().build()).onSuccessTask(told -> Tasks.forResult(line("op", "age",
                        "said", told.ageLower() == null ? "declined" : "shared", "low", orZero(told.ageLower()), "high", orZero(told.ageUpper()))));
            });
        }).addOnCompleteListener(done -> say(done.isSuccessful() ? done.getResult() : line("op", "age", "said", "failed", "why", String.valueOf(done.getException()))));
    }

    private static int orZero(Integer value) {
        return value == null ? 0 : value;
    }

    private static boolean ok(BillingResult result) {
        return result.getResponseCode() == BillingResponseCode.OK;
    }

    private void onUi(Runnable then) {
        Activity activity = getActivity();
        if (activity != null) {
            activity.runOnUiThread(() -> {
                if (client != null) {
                    then.run();
                }
            });
        }
    }

    private void refuse(String product, String error) {
        say(line("op", "bought", "product", product, "error", error));
    }

    private static JSONObject deal(String op, Purchase one) {
        return line("op", op, "error", "", "product", one.getProducts().get(0), "tx", one.getPurchaseToken(), "jws", one.getPurchaseToken());
    }

    private void say(JSONObject answer) {
        emitSignal(SAID, answer.toString());
    }

    /** 이름, 값, 이름, 값 … */
    private static JSONObject line(Object... pairs) {
        JSONObject out = new JSONObject();
        try {
            for (int i = 0; i < pairs.length; i += 2) {
                out.put((String) pairs[i], pairs[i + 1]);
            }
        } catch (JSONException e) {
            throw new IllegalArgumentException(e);
        }
        return out;
    }

    private static List<String> strings(JSONArray raw) throws JSONException {
        List<String> out = new ArrayList<>();
        for (int i = 0; i < raw.length(); i++) {
            out.add(raw.getString(i));
        }
        return out;
    }
}
