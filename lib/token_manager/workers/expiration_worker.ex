defmodule TokenManager.Workers.ExpirationWorker do
  use GenServer

  alias TokenManager.Contexts.Tokens

  @default_interval 1_000

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, @default_interval)

    schedule_expiration(interval)

    {:ok, interval}
  end

  @impl true
  def handle_info(:release_expired, interval) do
    case Tokens.release_expired() do
      {:ok, _count} -> schedule_expiration(interval)
      {:error, :pool_not_initialized} -> schedule_expiration(interval)
    end

    {:noreply, interval}
  end

  defp schedule_expiration(interval) do
    Process.send_after(self(), :release_expired, interval)
  end
end
