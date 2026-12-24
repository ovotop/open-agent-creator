#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
for bad in 'key AKIAABCDEFGHIJKLMNOP' 'password: hunter2x' 'Secret: Abc12345' 'TOKEN=abcdef0123456789' 'sk-abcdefghijklmnop1234'; do
  write_good_memory "$dir"
  printf '%s\n' "$bad" >> "$dir/MEMORY.md"
  run_cmd "$MEM" lint --scope user --agent alpha
  assert_rc 1
  assert_contains "$OUT" "6:"
done
write_good_memory "$dir"
printf '%s\n%s\n' '-----BEGIN RSA PRIVATE KEY-----' 'MIIBOgIBAAJBAKj34GkxFhD90vcNLYLInFEX6Ppy1tPf9Cnzj4p4WGeKLs1Pt8Qu' >> "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "6:"
write_good_memory "$dir"
printf 'api-key = abc12345\n' >> "$dir/notes/example.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "6:"
write_good_memory "$dir"
printf 'token 估算仅出现在说明文字中\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
