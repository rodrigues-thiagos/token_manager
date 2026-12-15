defmodule TokenManagerWeb.Router do
  use TokenManagerWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", TokenManagerWeb do
    pipe_through :api

    get "/tokens", TokenController, :index
    get "/tokens/:id", TokenController, :show
    get "/tokens/:token_id/usages", TokenUsageController, :index

    post "/token-usages", TokenUsageController, :create
    post "/tokens/release-all", TokenController, :release_all
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:token_manager, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through [:fetch_session, :protect_from_forgery]

      live_dashboard "/dashboard", metrics: TokenManagerWeb.Telemetry
    end
  end
end
