defmodule TokenManagerWeb.TokenJSON do
  def index(%{tokens: tokens}) do
    %{data: Enum.map(tokens, &data/1)}
  end

  def show(%{token: token}) do
    %{data: data(token)}
  end

  def release_all(%{count: count}) do
    %{data: %{released_count: count}}
  end

  defp data(token) do
    %{
      id: token.id,
      available: token.available,
      user_id: token.user_id,
      allocated_at: token.allocated_at,
      expires_at: token.expires_at
    }
  end
end
