defmodule TokenManager.Data.Repositories.Tokens.TokenQueries do
  import Ecto.Query

  alias TokenManager.Data.Schemas.Token

  def count do
    from token in Token, select: count()
  end
end
