package store

import (
	"path/filepath"
	"testing"
)

func TestEnrollIsIdempotent(t *testing.T) {
	st, err := New(Config{Driver: "file", Path: filepath.Join(t.TempDir(), "e.json")})
	if err != nil {
		t.Fatal(err)
	}

	first, created, err := st.Enroll(Enrollment{Subject: "sub-1", Username: "zhangsan", CohortID: "demo-cohort-1"})
	if err != nil {
		t.Fatal(err)
	}
	if !created {
		t.Fatal("首次报名 created = false")
	}

	second, created, err := st.Enroll(Enrollment{Subject: "sub-1", Username: "zhangsan", CohortID: "demo-cohort-1"})
	if err != nil {
		t.Fatal(err)
	}
	if created {
		t.Fatal("重复报名 created = true，应为既有记录")
	}
	if !second.CreatedAt.Equal(first.CreatedAt) {
		t.Fatalf("重复报名返回了新记录：%v vs %v", second.CreatedAt, first.CreatedAt)
	}
	rows, err := st.BySubject("sub-1")
	if err != nil {
		t.Fatal(err)
	}
	if len(rows) != 1 {
		t.Fatalf("记录数 = %d, want 1", len(rows))
	}
}

func TestEnrollPersistsAcrossOpen(t *testing.T) {
	path := filepath.Join(t.TempDir(), "nested", "e.json")
	st, err := New(Config{Driver: "file", Path: path})
	if err != nil {
		t.Fatal(err)
	}
	if _, _, err := st.Enroll(Enrollment{Subject: "sub-1", CohortID: "demo-cohort-1"}); err != nil {
		t.Fatal(err)
	}

	reopened, err := New(Config{Driver: "file", Path: path})
	if err != nil {
		t.Fatal(err)
	}
	rows, err := reopened.BySubject("sub-1")
	if err != nil {
		t.Fatal(err)
	}
	if len(rows) != 1 || rows[0].CohortID != "demo-cohort-1" {
		t.Fatalf("重开后记录 = %+v", rows)
	}
}

func TestBySubjectSeparatesLearners(t *testing.T) {
	st, err := New(Config{Driver: "file", Path: filepath.Join(t.TempDir(), "e.json")})
	if err != nil {
		t.Fatal(err)
	}
	for _, subject := range []string{"sub-1", "sub-2"} {
		if _, _, err := st.Enroll(Enrollment{Subject: subject, CohortID: "demo-cohort-1"}); err != nil {
			t.Fatal(err)
		}
	}

	rows, err := st.BySubject("sub-1")
	if err != nil {
		t.Fatal(err)
	}
	if len(rows) != 1 {
		t.Fatalf("sub-1 记录数 = %d", len(rows))
	}
	rows, err = st.BySubject("sub-9")
	if err != nil {
		t.Fatal(err)
	}
	if len(rows) != 0 {
		t.Fatalf("无关用户拿到了记录：%+v", rows)
	}
}

func TestOpenRejectsEmptyPath(t *testing.T) {
	if _, err := New(Config{Driver: "file", Path: ""}); err == nil {
		t.Fatal("空路径应报错")
	}
}
