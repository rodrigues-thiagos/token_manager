defmodule TokenManagerWeb.TokenUsageJSON do
  def index(%{usages: usages}) do
    %{data: Enum.map(usages, &data/1)}
  end

  def show(%{usage: usage}) do
    %{data: data(usage)}
  end

  defp data(usage) do
    %{
      id: usage.id,
      token_id: usage.token_id,
      user_id: usage.user_id,
      allocated_at: usage.allocated_at,
      expires_at: usage.expires_at,
      released_at: usage.released_at
    }
  end
end
