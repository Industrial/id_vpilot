# The module on a VM: the user service comes up for a lingering user, serves
# its socket, starts a session (a stand-in for claude that draws an input
# box), takes a prompt, and stops it. Nothing here calls a model.
self: {
  name = "id_vpilot";

  nodes.machine = {pkgs, ...}: {
    environment.systemPackages = [pkgs.curl];
    imports = [self.nixosModules.default];
    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
      linger = true;
    };
    services.id_vpilot = {
      enable = true;
      autoStart = true;
      # A stand-in that draws an input box and echoes what is typed.
      claude = "${pkgs.writeShellScript "claude" ''
        printf '\033[2J\033[H fake claude\r\n────────────\r\n❯ \r\n────────────\r\n'
        while IFS= read -r line; do printf 'got: %s\r\n' "$line"; done
      ''}";
    };
  };

  testScript = ''
    def alice(cmd):
        return machine.succeed(f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'")

    machine.wait_for_unit("user@1000.service")
    machine.wait_until_succeeds("test -S /run/user/1000/vpilot/api.sock", timeout=60)

    with subtest("the socket is the user's alone"):
        machine.succeed("test \"$(stat -c %a /run/user/1000/vpilot/api.sock)\" = 600")
        machine.succeed("test \"$(stat -c %a /run/user/1000/vpilot)\" = 700")

    with subtest("the graph: a 0700 store, a 0600 token, served on loopback to its bearer only"):
        machine.wait_until_succeeds("test -s /run/user/1000/vpilot/graph.token", timeout=30)
        machine.succeed("test \"$(stat -c %a /run/user/1000/vpilot/graph.token)\" = 600")
        machine.succeed("test \"$(stat -c %a /home/alice/.local/state/vpilot/graph)\" = 700")
        machine.succeed("test -f /home/alice/.local/state/vpilot/graph/graph.jsonl")
        machine.wait_for_open_port(7817)
        machine.succeed("curl -s -o /dev/null -w %{http_code} http://127.0.0.1:7817/rpc/ws | grep -qx 401")
        machine.fail("curl -s -o /dev/null -w %{http_code} -H \"Authorization: Bearer $(cat /run/user/1000/vpilot/graph.token)\" http://127.0.0.1:7817/rpc/ws | grep -qx 401")

    with subtest("a session starts, is idle, takes a prompt and stops"):
        alice("mkdir -p ~/work")
        alice("vpilot start ~/work")
        machine.wait_until_succeeds("su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 vpilot ls' | grep -q idle", timeout=30)
        sid = alice("vpilot ls | awk \"NR==2 {print \\$1}\"").strip()
        alice(f"vpilot send {sid} hello")
        machine.wait_until_succeeds(f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 vpilot screen {sid}' | grep -q 'got: hello'", timeout=30)
        alice(f"vpilot stop {sid}")
        machine.fail(f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 vpilot ls' | grep -q {sid}")

    with subtest("stopping the service removes its sockets"):
        machine.succeed("systemctl --user -M alice@ stop vpilot.service")
        machine.fail("test -e /run/user/1000/vpilot/api.sock")
        machine.fail("test -e /run/user/1000/vpilot/graph.token")
        machine.fail("systemctl --user -M alice@ is-failed vpilot.service")
  '';
}
