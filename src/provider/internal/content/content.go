// Package content 是内容数据的读取与装配层。
//
// 事实源在 OSS（桶 qtclass-provider 的 content/ 前缀），provider 运行时读取；
// 开发与测试用 QTCLASS_CONTENT_DIR 指本地目录直读。二进制里不带任何内容数据——
// 改内容 = 传 OSS，不改代码、不发版。
// 仓内 tests/fixtures/content/ 只是内容同步快照：不进镜像、不被服务读取；测试用合成夹具 sample-content。
package content

import (
	"fmt"
	"strconv"
)

// ContentVersion 内容载荷契约版本。
// Lite 按它判断自己能否渲染：版本不认识时页面给提示，不猜字段。
const ContentVersion = 1

// Assemble 把五份 Lite 数据装成一次下发的载荷（{"version":1,"courses":…}）。
// 五份数据各自成文件便于逐条改，装配只做拼接、零转写零漂移。
// 任何一份缺失或为空都整体报错——宁可 503 也不给半份载荷。
func Assemble(liteCourses, cohorts, examples, lessons, tasks []byte) ([]byte, error) {
	parts := map[string][]byte{
		"lite-courses.json": liteCourses,
		"cohorts.json":      cohorts,
		"examples.json":     examples,
		"lessons.json":      lessons,
		"tasks.json":        tasks,
	}
	for name, b := range parts {
		if len(b) == 0 {
			return nil, fmt.Errorf("content: %s 缺失或为空", name)
		}
	}
	size := len(liteCourses) + len(cohorts) + len(examples) + len(lessons) + len(tasks) + 96
	body := make([]byte, 0, size)
	body = append(body, `{"version":`...)
	body = append(body, strconv.Itoa(ContentVersion)...)
	body = append(body, `,"courses":`...)
	body = append(body, liteCourses...)
	body = append(body, `,"cohorts":`...)
	body = append(body, cohorts...)
	body = append(body, `,"examples":`...)
	body = append(body, examples...)
	body = append(body, `,"lessons":`...)
	body = append(body, lessons...)
	body = append(body, `,"tasks":`...)
	body = append(body, tasks...)
	body = append(body, '}')
	return body, nil
}
