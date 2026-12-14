package store

import (
	"testing"
	"time"
)

// oss 驱动的纯函数测试：键编解码与读序。真实 OSS 的读写不进单测
// （单测无凭证、也打不到桶），线上靠 /admin/enrollments 验收。

func TestObjectKeyRoundTrip(t *testing.T) {
	key, err := objectKey("demo-cohort-1", "sub-1")
	if err != nil {
		t.Fatal(err)
	}
	if key != "learn/enrollments/demo-cohort-1/sub-1" {
		t.Fatalf("key = %q", key)
	}
	cohortID, subject, ok := parseKey(key)
	if !ok || cohortID != "demo-cohort-1" || subject != "sub-1" {
		t.Fatalf("parseKey = (%q, %q, %v)", cohortID, subject, ok)
	}
}

func TestObjectKeyRejectsSlash(t *testing.T) {
	if _, err := objectKey("a/b", "sub-1"); err == nil {
		t.Error("班号含 / 应报错（否则键会错位）")
	}
	if _, err := objectKey("cohort", "x/y"); err == nil {
		t.Error("sub 含 / 应报错")
	}
	if _, err := objectKey("", "sub-1"); err == nil {
		t.Error("空班号应报错")
	}
}

func TestParseKeySkipsForeignKeys(t *testing.T) {
	for _, key := range []string{
		"learn/enrollments/",           // 缺两段
		"learn/enrollments/cohort",     // 缺 sub
		"learn/enrollments/cohort/a/b", // 多一层
		"identity/sub/sub-1",           // 别的前缀
		"learn/enrollments//sub-1",     // 空班号
		"enrollments/cohort/sub-1",     // 分组前的旧平铺键，不再认
	} {
		if _, _, ok := parseKey(key); ok {
			t.Errorf("parseKey(%q) 不该通过", key)
		}
	}
}

// 两个驱动读序一致：都按报名先后。
func TestSortByCreatedAt(t *testing.T) {
	base := time.Date(2026, 12, 9, 0, 0, 0, 0, time.UTC)
	rows := []Enrollment{
		{Subject: "late", CreatedAt: base.Add(2 * time.Hour)},
		{Subject: "early", CreatedAt: base},
		{Subject: "mid", CreatedAt: base.Add(time.Hour)},
	}
	sortByCreatedAt(rows)
	if rows[0].Subject != "early" || rows[1].Subject != "mid" || rows[2].Subject != "late" {
		t.Fatalf("排序结果 = %v", []string{rows[0].Subject, rows[1].Subject, rows[2].Subject})
	}
}

// 驱动开关：file/oss 之外要报错，oss 缺桶名要报错。
func TestNewDriverSwitch(t *testing.T) {
	if _, err := New(Config{Driver: "s3", Path: "x"}); err == nil {
		t.Error("未知驱动应报错")
	}
	if _, err := New(Config{Driver: "oss", Path: ""}); err == nil {
		t.Error("oss 空桶名应报错")
	}
	// oss 有桶名但没凭证：也应在构造时报错，不许带病启动
	// （显式清空四种凭证来源，避免本机/CI 恰好配了凭证让断言落空）
	for _, k := range []string{"OSS_ACCESS_KEY_ID", "OSS_ACCESS_KEY_SECRET", "ALIBABA_CLOUD_ACCESS_KEY_ID", "ALIBABA_CLOUD_ACCESS_KEY_SECRET"} {
		t.Setenv(k, "")
	}
	if _, err := New(Config{Driver: "oss", Path: "qtclass-provider"}); err == nil {
		t.Error("oss 无凭证应报错")
	}
	// file 空路径
	if _, err := New(Config{Driver: "file", Path: ""}); err == nil {
		t.Error("file 空路径应报错")
	}
}
