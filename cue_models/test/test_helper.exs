require Logger

capture_logs = System.get_env("TESTING_CAPTURE_LOGS") != "false"
ExUnit.start(capture_log: capture_logs)

if System.get_env("TESTING_INTEGRATION") != "1" do
  ExUnit.configure(exclude: [integration: true])
end

if capture_logs == false do
  Logger.configure(level: :info)
end
