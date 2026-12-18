// Package config 提供集中化环境变量配置。
package config

import (
	"os"
	"strings"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

// Config 是服务端全部配置。
// 上游有两个：qtcloud-auth（身份）与 qtcloud-course（课程/课时内容实体）；
// 应用侧展示侧车与报名记录在 OSS，内容不进代码。
type Config struct {
	Addr          string // 监听地址，默认 ":8080"
	APIBaseURL    string // API 网关基址（QTCLASS_API_BASE_URL），派生唯一上游：身份云 = <base>/qtcloud-auth
	StoreDriver   string // 报名记录存储驱动（QTCLASS_STORE_DRIVER）：file（默认）/ oss
	StorePath     string // 存储位置（QTCLASS_STORE_PATH）：file 为文件路径，oss 为桶名
	ContentDir    string // 侧车目录（QTCLASS_CONTENT_DIR）：本地直读，开发与 e2e 用；为空走 OSS
	ContentBucket string // 侧车桶（QTCLASS_CONTENT_BUCKET）：OSS 桶名，侧车在 content/ 前缀
	CourseDir     string // 课程云导出目录（QTCLASS_COURSE_DIR）：本地直读 courses.json / lessons.json；为空时用 ContentDir/cloud
}

// Load 从环境变量加载配置，缺失时使用默认值。
func Load() *Config {
	return &Config{
		Addr:          getEnv("LISTEN_ADDR", ":8080"),
		APIBaseURL:    getEnv("QTCLASS_API_BASE_URL", "https://api.quanttide.com"),
		StoreDriver:   getEnv("QTCLASS_STORE_DRIVER", "file"),
		StorePath:     getEnv("QTCLASS_STORE_PATH", "enrollments.json"),
		ContentDir:    getEnv("QTCLASS_CONTENT_DIR", ""),
		ContentBucket: getEnv("QTCLASS_CONTENT_BUCKET", ""),
		CourseDir:     getEnv("QTCLASS_COURSE_DIR", ""),
	}
}

// AuthBase 身份云上游基址（qtcloud-auth）。
func (c *Config) AuthBase() string { return identity.AuthBaseURL(c.APIBaseURL) }

// CourseBase 课程云基址（内容实体上游，<base>/qtcloud-course）。
func (c *Config) CourseBase() string { return strings.TrimRight(c.APIBaseURL, "/") + "/qtcloud-course" }

// LearnBase 学习云基址（班级与报名上游，<base>/qtcloud-learn）。
func (c *Config) LearnBase() string { return strings.TrimRight(c.APIBaseURL, "/") + "/qtcloud-learn" }

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}
