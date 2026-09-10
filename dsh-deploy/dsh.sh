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
  update          拉取最新镜像并重建 (镜像为 latest 标签)
  clean           停止并删除容器 (保留配置与镜像)
EOF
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
        $COMPOSE pull
        $COMPOSE up -d
        echo "升级完成。"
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
