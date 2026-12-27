// App Store payments (StoreKit 2). tools/ios_run.sh puts this file in place of the exported project's dummy.swift; native.cpp.txt calls tick() four times a second.
// The game (game/net/store_door.gd) writes one JSON request into FIVE_STORE_ASK and reads one JSON answer at a time from FIVE_STORE_SAY.
// A purchase is finished only after our server has granted it ("finish"): until then the App Store hands it over again at every launch, so money is never lost.
import DeclaredAgeRange
import Foundation
import StoreKit
import UIKit

@objc(FiveStore) final class FiveStore: NSObject {
	private static var answers: [String] = []
	private static var watching = false

	@objc static func tick() {
		if let raw = getenv("FIVE_STORE_ASK") {
			let text = String(cString: raw)
			unsetenv("FIVE_STORE_ASK")
			if let ask = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] {
				Task { @MainActor in await handle(ask) }
			}
		}
		if getenv("FIVE_STORE_SAY") == nil, !answers.isEmpty {
			setenv("FIVE_STORE_SAY", answers.removeFirst(), 1)
		}
	}

	@MainActor private static func say(_ answer: [String: Any]) {
		if let data = try? JSONSerialization.data(withJSONObject: answer), let text = String(data: data, encoding: .utf8) {
			answers.append(text)
		}
	}

	private static func deal(_ result: VerificationResult<Transaction>) -> [String: Any] {
		let bought = result.unsafePayloadValue
		return ["product": bought.productID, "tx": String(bought.id), "jws": result.jwsRepresentation]
	}

	@MainActor private static func handle(_ ask: [String: Any]) async {
		switch ask["op"] as? String {
		case "watch": watch()
		case "age": say(await age())
		case "products":
			let found = (try? await Product.products(for: ask["ids"] as? [String] ?? [])) ?? []
			say(["op": "products", "list": found.map { ["product": $0.id, "price": $0.displayPrice] }])
		case "buy": await buy(ask["product"] as? String ?? "", for: ask["account"] as? String ?? "")
		case "finish":
			for await result in Transaction.unfinished where String(result.unsafePayloadValue.id) == ask["tx"] as? String {
				await result.unsafePayloadValue.finish()
			}
		case "restore":
			do {
				try await AppStore.sync()
			} catch {
				say(["op": "restored", "error": "cancelled", "list": [Any]()])
				return
			}
			var list: [[String: Any]] = []
			for await result in Transaction.currentEntitlements {
				list.append(deal(result))
			}
			say(["op": "restored", "error": "", "list": list])
		default: break
		}
	}

	@MainActor private static func buy(_ id: String, for account: String) async {
		var answer: [String: Any] = ["op": "bought", "product": id, "error": "failed"]
		do {
			guard let product = try await Product.products(for: [id]).first else {
				answer["error"] = "unavailable"
				say(answer)
				return
			}
			var options: Set<Product.PurchaseOption> = []
			if let owner = UUID(uuidString: account) {
				options.insert(.appAccountToken(owner))
			}
			switch try await product.purchase(options: options) {
			case .success(let result):
				answer.merge(deal(result)) { _, new in new }
				answer["error"] = ""
			case .userCancelled: answer["error"] = "cancelled"
			case .pending: answer["error"] = "pending"
			@unknown default: break
			}
		} catch {
			answer["why"] = String(describing: error)
		}
		say(answer)
	}

	// Age category laws (Texas since June 2026, California since January 2027): Apple tells us whether they apply to this person, and only then do we ask for the
	// category. Parents approve downloads and purchases in Apple's own screens. The answer stays on the phone. said: none (not asked) / shared / declined / failed
	@MainActor private static func age() async -> [String: Any] {
		var answer: [String: Any] = ["op": "age", "said": "none"]
		guard #available(iOS 26.2, *), await ageApplies(), let host = topController() else { return answer }
		do {
			switch try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: host) {
			case .sharing(let range):
				answer["said"] = "shared"
				answer["low"] = range.lowerBound ?? 0
				answer["high"] = range.upperBound ?? 0
			case .declinedSharing: answer["said"] = "declined"
			@unknown default: break
			}
		} catch {
			answer["said"] = "failed"
			answer["why"] = String(describing: error)
		}
		return answer
	}

	@available(iOS 26.2, *) private static func ageApplies() async -> Bool {
		if #available(iOS 26.4, *) {
			return ((try? await AgeRangeService.shared.requiredRegulatoryFeatures) ?? []).contains(.declaredAgeRangeRequired)
		}
		return (try? await AgeRangeService.shared.isEligibleForAgeFeatures) ?? false
	}

	@MainActor private static func topController() -> UIViewController? {
		let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
		var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
		while let next = top?.presentedViewController { top = next }
		return top
	}

	// Paid but not granted yet (the app died, the network was gone), approved later by a parent, bought on another device.
	@MainActor private static func watch() {
		guard !watching else { return }
		watching = true
		Task { @MainActor in
			for await result in Transaction.unfinished {
				say(deal(result).merging(["op": "paid"]) { old, _ in old })
			}
			for await result in Transaction.updates {
				say(deal(result).merging(["op": "paid"]) { old, _ in old })
			}
		}
	}
}
