// 친구 초대의 보상 (docs/SERVER.md): 초대받은 사람이 첫 스테이지를 깨면 두 사람에게 우편으로, 초대한 사람의 누적 보상 단계도 이때.
// 코드를 등록만 해도 주면 새 기기 번호를 만들 때마다 받을 수 있다 (2026-12-28). 한 판은 서버 시계로 5분이라 되풀이해도 남는 것이 없다.
import type { Queryable } from "./db.ts";
import { bal, rewardOf, type GameData, type Row } from "./gamedata.ts";
import { sendMail } from "./mail.ts";

/** 이 사람이 초대받았고, 깬 스테이지가 있고, 아직 주지 않았으면 지금 준다 (초대마다 한 번). 주었나를 돌려준다 */
export async function payInvite(q: Queryable, data: GameData, inviteeId: string, now: Date): Promise<boolean> {
	const due = await q.query<{ inviter_id: string }>(
		`UPDATE invites SET paid_at = $2
		 WHERE invitee_id = $1 AND paid_at IS NULL AND EXISTS (SELECT 1 FROM story_stars WHERE player_id = $1) RETURNING inviter_id`,
		[inviteeId, now],
	);
	if (due.rows.length === 0) return false;
	const inviterId = due.rows[0].inviter_id;
	const name = async (id: string) => (await q.query<{ nickname: string }>("SELECT nickname FROM players WHERE id = $1", [id])).rows[0].nickname;
	await sendMail(q, data, inviteeId, {
		kind: "invite",
		title: { key: "mail.invitee.title" },
		body: { key: "mail.invitee.body", args: [await name(inviterId)] },
		...rewardOf(bal<Row>(data, "invite.invitee", {})),
	}, now);
	const count = (await q.query<{ invited: number }>("UPDATE players SET invited = invited + 1 WHERE id = $1 RETURNING invited", [inviterId])).rows[0].invited;
	if (count <= Number(bal(data, "invite.max_friends", 50))) {
		await sendMail(q, data, inviterId, {
			kind: "invite",
			title: { key: "mail.inviter.title" },
			body: { key: "mail.inviter.body", args: [await name(inviteeId)] },
			...rewardOf(bal<Row>(data, "invite.inviter", {})),
		}, now);
	}
	for (const m of bal<Row[]>(data, "invite.milestones", [])) {
		const need = Number(m.friends);
		if (count < need) continue;
		const fresh = await q.query("INSERT INTO invite_milestones (player_id, friends) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING friends", [inviterId, need]);
		if (fresh.rows.length === 0) continue;
		await sendMail(q, data, inviterId, {
			kind: "invite",
			title: { key: "mail.milestone.title", args: [need] },
			body: { key: "mail.milestone.body", args: [need] },
			...rewardOf(m),
		}, now);
	}
	return true;
}
