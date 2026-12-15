defmodule TokenManagerWeb.ErrorJSONTest do
  use ExUnit.Case, async: true

  import Phoenix.ConnTest

  alias TokenManager.Data.Schemas.TokenUsage
  alias TokenManagerWeb.FallbackController

  test "renders 404" do
    assert TokenManagerWeb.ErrorJSON.render("404.json", %{}) == %{errors: %{detail: "Not Found"}}
  end

  test "renders 500" do
    assert TokenManagerWeb.ErrorJSON.render("500.json", %{}) ==
             %{errors: %{detail: "Internal Server Error"}}
  end

  test "fallback includes validation fields inside the error envelope" do
    changeset = TokenUsage.changeset(%TokenUsage{}, %{})
    conn = FallbackController.call(build_conn(), {:error, changeset})

    assert %{
             "errors" => %{
               "detail" => "Validation failed",
               "fields" => %{"user_id" => ["can't be blank"]}
             }
           } = json_response(conn, 422)
  end
end
