#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
for bad in '参考 /home/alice/notes.md' '配置见 ~/.config/app' '参考/home/alice/notes.md' '见~/.config/app' '位置：/etc/hosts' 'PATH=/usr/bin'; do
  write_good_memory "$dir"
  printf '%s\n' "$bad" >> "$dir/MEMORY.md"
  run_cmd "$MEM" lint --scope user --agent alpha
  assert_rc 1
  assert_contains "$OUT" "1:"
done
write_good_memory "$dir"
printf '绝对路径 /etc/hosts 不应出现\n' >> "$dir/notes/example.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "1:"
write_good_memory "$dir"
printf '未引用笔记 /abs/path 不检查\n' > "$dir/notes/unref.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
# CJK slash-compounds are not paths and must stay compliant
write_good_memory "$dir"
printf '用户/项目级记忆 读/写 是/否 输入/输出\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
