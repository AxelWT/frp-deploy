#!/usr/bin/env bash
set -euo pipefail

# 切换到脚本所在目录,确保能找到 docker-compose.yml
cd "$(dirname "$0")"

COMPOSE="docker compose"
NAME="dsh"
URL="http://127.0.0.1:3080"

usage() {
    cat <<EOF
Usage: $(basename "$0") <command>

Commands:
  start           启动容器 (docker compose up -d)
  stop            停止容器
  restart         重启容器
  status          查看容器状态 + 健康检查
  logs            跟踪日志 (Ctrl+C 退出)
  update          升级: 按 Dockerfile 重建镜像(拉最新基础镜像) + 重建容器 + 升级插件到最新
  upgrade-plugins 只把 profile 里的插件升级到最新兼容版本(容器需在运行)
  clean           停止并删除容器 (保留配置与镜像)
EOF
}

# 把容器内 profile 的插件升级到最新版本。
# dsh 的插件通过 pnpm 安装在 profile 目录(~/.dsh/profiles/web)。
# 不升级的话, 新版 dsh 会因 peer 不匹配跳过旧版插件。
upgrade_plugins() {
    if ! check_running; then
        echo "错误: 容器未运行,无法升级插件,请先 $0 start" >&2
        exit 1
    fi
    # 镜像里没装 pnpm,通过 corepack 启用(按需下载,失败不致命)
    docker exec "$NAME" sh -c 'corepack enable pnpm 2>/dev/null || true'

    # 从 profile 的 package.json 读出所有插件目录,逐个安装 latest 并保留 bundles 列表不变。
    # 镜像里的 pnpm 是新版,store 路径与旧版不兼容,先带 --store-dir 对账一次(v10),
    # 之后 add 才能用同一 store(否则报 ERR_PNPM_UNEXPECTED_STORE)。
    docker exec "$NAME" sh -c '
        set -e
        cd /workspace/.dsh/profiles/web
        pnpm install --store-dir /workspace/.dsh/.pnpm-store/v10 >/dev/null 2>&1 || true
        pkgs=$(node -e "const p=require(\"./package.json\");console.log(Object.keys(p.dependencies||{}).map(x=>x+\"@latest\").join(\" \"))")
        pnpm add --store-dir /workspace/.dsh/.pnpm-store/v10 $pkgs 2>&1 | tail -20
    '
    echo "插件已升级。"
}

check_running() {
    docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null | grep -q true
}

case "${1:-}" in
    start)
        if [ ! -f .env ]; then
            echo "错误: 缺少 .env,请先: cp .env.example .env 并填入 DEEPSEEK_API_KEY" >&2
            exit 1
        fi
        $COMPOSE up -d
        echo "已启动。访问: ${URL}  查看日志: $0 logs"
        ;;
    stop)
        $COMPOSE stop
        echo "已停止。"
        ;;
    restart)
        $COMPOSE restart
        echo "已重启。"
        ;;
    status)
        $COMPOSE ps
        echo "--- dsh 健康检查 ---"
        if check_running; then
            if curl -sf -o /dev/null "$URL"; then
                echo "服务正常: ${URL}"
            else
                echo "容器运行中但 ${URL} 暂未响应(可能仍在启动)"
            fi
        else
            echo "容器未运行"
        fi
        ;;
    logs)
        $COMPOSE logs -f
        ;;
    update)
        # 镜像 = smanx 基础镜像 + Dockerfile 里的工具层; --pull 保证基础镜像取最新
        $COMPOSE build --pull
        # 先重建容器(确保跑的是新镜像), 再升级插件
        $COMPOSE up -d --force-recreate
        upgrade_plugins
        docker image prune -f >/dev/null   # 清掉被替换的旧镜像层
        echo "升级完成。"
        ;;
    upgrade-plugins)
        upgrade_plugins
        ;;
    clean)
        $COMPOSE down
        echo "已清理容器(配置与镜像保留)。"
        ;;
    *)
        usage
        exit 1
        ;;
esac
