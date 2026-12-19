package main

import (
	"fmt"
	"log"
	"net/http"
	"path/filepath"

	"github.com/quanttide/qtclass-provider/internal/config"
	"github.com/quanttide/qtclass-provider/internal/content"
	"github.com/quanttide/qtclass-provider/internal/handler"
	"github.com/quanttide/qtclass-provider/internal/learn"
	"github.com/quanttide/qtclass-provider/internal/middleware"
	payclient "github.com/quanttide/qtclass-provider/internal/pay"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

func main() {
	cfg := config.Load()
	mux, err := buildRouter(cfg)
	if err != nil {
		log.Fatalf("router: %v", err)
	}
	log.Printf("qtclass-provider starting on %s (auth=%s)", cfg.Addr, cfg.AuthBase())
	if err := http.ListenAndServe(cfg.Addr, middleware.WithCORS(mux)); err != nil {
		log.Fatalf("server error: %v", err)
	}
}

// buildRouter 组装路由。内容实体（Course / Lesson）从课程云读取；
// qtclass 侧车（班级展示字段 / 示例）在 OSS
// （QTCLASS_CONTENT_BUCKET 的 content/ 前缀），本地与 e2e 用 QTCLASS_CONTENT_DIR 目录直读；
// 班级核心字段、报名与学习者来自学习云（<API_BASE>/qtcloud-learn）；
// 身份校验转发 qtcloud-auth。
func buildRouter(cfg *config.Config) (*http.ServeMux, error) {
	learnClient := learn.New(cfg.LearnBase())
	src, err := contentSource(cfg, learnClient)
	if err != nil {
		return nil, err
	}
	contentHandler := handler.NewContentHandler(src)
	auth := identity.New(cfg.AuthBase())
	meHandler := handler.NewMeHandler(auth)
	enrollHandler := handler.NewCloudEnrollmentHandler(auth, learnClient)
	cohortHandler := handler.NewCohortHandler(auth, src)
	var payClient *payclient.Client
	if cfg.PayEnabled() {
		tokens := payclient.NewTokenSource(cfg.AuthBase(), cfg.AuthClientID, cfg.AuthClientSecret)
		payClient = payclient.New(cfg.PayBaseURL, tokens)
	}
	payHandler := handler.NewPayHandler(auth, payClient)

	mux := http.NewServeMux()

	// 内容（事实源 OSS content/；本地目录只给开发与测试）
	mux.HandleFunc("GET /courses", contentHandler.List)
	mux.HandleFunc("GET /cohorts", contentHandler.Cohorts)
	mux.HandleFunc("GET /tasks", contentHandler.Tasks)
	mux.HandleFunc("GET /content", contentHandler.Content)

	// 身份（唯一上游：qtcloud-auth）
	mux.HandleFunc("GET /me", meHandler.ServeHTTP)

	// 报名（登录后写一条记录；身份以身份云为准）
	// 后台读全量报名需管理员角色（身份云 role=admin）
	mux.HandleFunc("POST /enroll", enrollHandler.Enroll)
	mux.HandleFunc("GET /enrollments", enrollHandler.List)
	mux.HandleFunc("GET /admin/enrollments", enrollHandler.AdminList)

	// 班级写回（管理员；更新学习云 Class，状态只进不退；响应合并侧车展示字段）
	mux.HandleFunc("PUT /admin/cohorts/{id}", cohortHandler.Update)

	// 支付（qtcloud-pay 代理；未配置 QTCLOUD_PAY_API_BASE 或 qtcloud-auth 服务账号凭据时返回 503，不影响既有接口）
	mux.HandleFunc("GET /wallet", payHandler.Wallet)
	mux.HandleFunc("GET /wallet/transactions", payHandler.WalletTransactions)
	mux.HandleFunc("GET /wallet/coupons", payHandler.WalletCoupons)
	mux.HandleFunc("GET /wallet/vouchers", payHandler.WalletVouchers)
	mux.HandleFunc("POST /orders", payHandler.CreateOrder)
	mux.HandleFunc("GET /orders/{id}", payHandler.GetOrder)
	mux.HandleFunc("POST /pay", payHandler.Pay)
	mux.HandleFunc("GET /pay/query/{id}", payHandler.PayQuery)
	mux.HandleFunc("POST /admin/wallet/coupons", payHandler.AdminIssueCoupon)
	mux.HandleFunc("POST /admin/wallet/vouchers", payHandler.AdminIssueVoucher)
	mux.HandleFunc("GET /learn/quote", payHandler.ConsumeQuote)
	mux.HandleFunc("POST /learn/consume", payHandler.Consume)
	mux.HandleFunc("GET /admin/wallet", payHandler.AdminWallet)
	mux.HandleFunc("GET /admin/wallet/transactions", payHandler.AdminWalletTransactions)
	mux.HandleFunc("GET /admin/wallet/coupons", payHandler.AdminWalletCoupons)
	mux.HandleFunc("GET /admin/wallet/vouchers", payHandler.AdminWalletVouchers)

	// Health
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok\n"))
	})

	return mux, nil
}

// contentSource 选内容读取面：
//   - 本地 / e2e：QTCLASS_CONTENT_DIR 直读侧车与本地众包夹具，课程云实体读 QTCLASS_COURSE_DIR（缺省 ContentDir/cloud）
//   - 生产：侧车走 OSS 桶（QTCLASS_CONTENT_BUCKET），课程云走 <API_BASE>/qtcloud-course，众包任务走 <API_BASE>/qtcloud-crowd
//
// 两者都没配就启动失败——内容读不到时线上只会白屏，不如起不来早暴露。
func contentSource(cfg *config.Config, learning content.Learning) (content.Source, error) {
	if cfg.ContentDir != "" {
		cloudDir := cfg.CourseDir
		if cloudDir == "" {
			cloudDir = filepath.Join(cfg.ContentDir, "cloud")
		}
		return content.NewDirSourceWithCourse(cfg.ContentDir, cloudDir), nil
	}
	if cfg.ContentBucket == "" {
		return nil, fmt.Errorf("内容源未配置：设 QTCLASS_CONTENT_DIR（本地目录）或 QTCLASS_CONTENT_BUCKET（OSS 桶）")
	}
	sidecar, err := content.NewOSSSidecar(cfg.ContentBucket)
	if err != nil {
		return nil, err
	}
	return content.NewAggregateWithCrowd(
		sidecar, content.NewHTTPCloud(cfg.CourseBase()), content.NewHTTPCrowd(cfg.CrowdBase()), learning,
	), nil
}
