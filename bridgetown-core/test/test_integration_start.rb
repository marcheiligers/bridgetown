# frozen_string_literal: true

require "helper"

class TestIntegrationStart < BridgetownUnitTest
  def setup
    # This test is kinda slow and almost certainly
    skip("Integration test spins up full Bridgetown instance in dev mode.") if ENV["BYPASS_TEST_IN_FULL_SUITE"]
  end

  describe "./bin/bridgetown start" do
    it "starts up and shuts down cleanly" do
      ssr_dir = File.join(__dir__, "ssr") # reusing the SSR test fixture

      rd, wr = IO.pipe

      server_pid = Process.spawn(
        { "BRIDGETOWN_ENV" => "test" },
        "bundle", "exec",
        "bridgetown", "start",
        "-P", "4001",
        chdir: ssr_dir,
        out: wr,
        err: wr
      )
      wr.close

      # wait for Bridgetown to be ready
      rd.timeout = 0.1
      Timeout.timeout(10) do
        loop do
          output = rd.gets
          puts output if output
          break if output&.match?(/Done!.*🎉.*Completed/)
          sleep 0.1
        rescue IO::TimeoutError
          sleep 0.1
          retry
        end
      end

      puts "started"
      # verify we can hit it
      response = Net::HTTP.get_response("127.0.0.1", "/", 4001)
      assert_equal "200", response.code
      puts "pinged"
    ensure
      begin
        # kill it (SIGINT == CTRL+C)
        Process.kill("INT", server_pid)
        children = Process.waitall
        assert_equal 1, children.count
      rescue Errno::ESRCH
        # Process is already dead
      end
    end
  end
end
