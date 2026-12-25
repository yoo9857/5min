-- 문 (src/gate.ts): 점검 중인지와 받아 주는 가장 낮은 앱 버전. 줄은 하나뿐이고 운영자가 배포 없이 바꾼다 (POST /v1/admin/gate · 대시보드 「문」).
-- maintenance_until 은 안내에 보일 예상 시각일 뿐, 그때가 되어도 저절로 열리지 않는다 (작업이 늦어질 수 있다).
-- min_* 가 비어 있으면 그 기기는 모든 버전을 받는다
CREATE TABLE gate (
	id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
	maintenance boolean NOT NULL DEFAULT false,
	maintenance_until timestamptz,
	min_android text NOT NULL DEFAULT '',
	min_ios text NOT NULL DEFAULT '',
	updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO gate DEFAULT VALUES;
