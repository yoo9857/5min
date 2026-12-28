## Android 내보내기에 네이티브 로그인 · 스토어 리뷰 창 · Google Play 결제(native/android/sign_in → bin/five_sign_in.aar, bash tools/android/build_sign_in.sh)을 넣는다.
## 의존성 버전은 native/android/sign_in/build.gradle 과 같게.
@tool
extends EditorExportPlugin

const AAR := "five_sign_in/bin/five_sign_in.aar"
const DEPENDENCIES: PackedStringArray = [
	"androidx.credentials:credentials:1.6.0",
	"androidx.credentials:credentials-play-services-auth:1.6.0",
	"com.google.android.libraries.identity.googleid:googleid:1.2.1",
	"com.google.android.play:review:2.0.2",
	"com.android.billingclient:billing:9.2.1",
	"com.google.android.play:age-signals:0.0.6",
]


func _get_name() -> String:
	return "FiveSignIn"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([AAR])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return DEPENDENCIES
