# Token Manager

API REST em Elixir e Phoenix para um desafio técnico de backend. Gerencia um pool fixo de 100 tokens UUID, com alocação concorrente, expiração automática e histórico de utilizações no PostgreSQL. Os tokens são criados no setup e reutilizados durante a operação.

## Funcionalidades

- Alocar um token por até 120 segundos. Cada token admite uma utilização ativa por vez, e um usuário pode solicitar vários tokens.
- Realocar o token com a utilização ativa mais antiga quando todos estiverem ocupados.
- Listar o pool com a disponibilidade atual, consultar um token e consultar seu histórico.
- Liberar utilizações expiradas automaticamente e encerrar em massa as utilizações abertas.
- Preservar o histórico e a consistência das escritas com transações e locks no PostgreSQL.

## Tecnologias

| Tecnologia | Versão ou requisito |
| --- | --- |
| Elixir | `~> 1.19.5` no [mix.exs](mix.exs). Validado com 1.19.5 para OTP 28. |
| Erlang/OTP | 28.5.0.3 no [.tool-versions](.tool-versions). |
| Phoenix | 1.7.26 no [mix.lock](mix.lock). |
| Ecto e Ecto SQL | 3.15.0, com Postgrex 0.23.0, no [mix.lock](mix.lock). |
| PostgreSQL | Validado com 18.7. |
| ExUnit | Incluído no Elixir. Testes de persistência usam o Ecto SQL Sandbox. |

## Como rodar

Tenha Git, Mix com Hex, as versões de Elixir e Erlang do `.tool-versions` e um PostgreSQL em execução. Se o Hex ainda não estiver instalado, execute `mix local.hex`. Um gerenciador compatível com `.tool-versions`, como o asdf, pode instalar o runtime com `asdf install` na raiz do clone.

```bash
git clone https://github.com/rodrigues-thiagos/token_manager.git
cd token_manager
```

Em desenvolvimento, a aplicação conecta ao PostgreSQL em `localhost` e usa o banco `token_manager_dev`. O usuário local padrão é `postgres`. Confira as credenciais de desenvolvimento em [config/dev.exs](config/dev.exs) e ajuste a configuração local se sua instalação usar outras credenciais ou outro host. O usuário precisa de permissão para criar o banco durante o setup ou de acesso a um banco já criado para executar as migrations e o seed. O ambiente de testes tem configuração própria em [config/test.exs](config/test.exs).

```bash
mix setup
mix phx.server
```

`mix setup` baixa as dependências e chama `mix ecto.setup`, que cria o banco, aplica as migrations e executa `priv/repo/seeds.exs`. O seed cria os 100 tokens em um banco vazio e preserva seus UUIDs quando executado novamente com o pool completo. O servidor de desenvolvimento fica em [http://localhost:4000](http://localhost:4000).

Para uma execução em produção, [config/runtime.exs](config/runtime.exs) exige `DATABASE_URL` e `SECRET_KEY_BASE`. A configuração também aceita `PHX_HOST`, `PORT` e `POOL_SIZE`. Em um release, defina `PHX_SERVER=true` para iniciar o servidor HTTP.

## API

| Método | Endpoint | Operação |
| --- | --- | --- |
| `GET` | `/api/tokens` | Lista os tokens e seu estado atual. |
| `GET` | `/api/tokens/:id` | Consulta um token pelo UUID. |
| `GET` | `/api/tokens/:token_id/usages` | Consulta o histórico de utilizações de um token. |
| `POST` | `/api/token-usages` | Aloca um token para um usuário. |
| `POST` | `/api/tokens/release-all` | Encerra todas as utilizações abertas. |

Execute os exemplos na ordem abaixo para alocar um token, consultar seu estado e histórico e, por fim, liberá-lo. Use o `data.token_id` da resposta real ao consultar um token. Os UUIDs e horários das respostas ilustram o formato retornado pela API.

```bash
BASE_URL=http://localhost:4000
```

### Alocar um token

**`POST /api/token-usages` · `201 Created`**

Envie `user_id` como UUID no body JSON. Se o mesmo campo aparecer na query string, vale o valor do body. Quando o pool estiver cheio, a operação encerra a utilização ativa mais antiga e reutiliza seu token.

```bash
curl -sS "$BASE_URL/api/token-usages" \
  -H 'Accept: application/json' \
  -H 'Content-Type: application/json' \
  --data '{"user_id":"78c6a6cb-377d-466b-8393-4f24c76109db"}'
```

```json
{
  "data": {
    "id": "29cc93a2-a468-42b7-8e35-f92333475e78",
    "token_id": "7ab6cbd0-df60-4d67-a9ac-ea747c7e9120",
    "user_id": "78c6a6cb-377d-466b-8393-4f24c76109db",
    "allocated_at": "2026-01-01T12:00:00.000000Z",
    "expires_at": "2026-01-01T12:02:00.000000Z",
    "released_at": null
  }
}
```

Erros possíveis incluem `400` com `User ID is required` para campo ausente do body e `Invalid user ID` para UUID inválido, valor nulo ou tipo incorreto. Uma falha de validação na persistência retorna `422`. Um pool vazio retorna `503` com `Token pool is not initialized`. Se nenhuma utilização puder ser selecionada para a alocação, o erro `503` traz `No available tokens`.

### Listar tokens

**`GET /api/tokens` · `200 OK`**

Retorna o pool ordenado pelo UUID do token. Quando um token está disponível, `user_id`, `allocated_at` e `expires_at` são nulos. O endpoint não recebe parâmetros de rota nem body. Se as tabelas existirem e o seed ainda não tiver sido executado, retorna `{"data":[]}` com `200`. Para erros de negociação JSON, veja [Respostas de erro](#respostas-de-erro).

```bash
curl -sS "$BASE_URL/api/tokens" -H 'Accept: application/json'
```

O exemplo abreviado mostra um dos tokens disponíveis no pool.

```json
{
  "data": [
    {
      "id": "82c6a6cb-377d-466b-8393-4f24c76109db",
      "available": true,
      "user_id": null,
      "allocated_at": null,
      "expires_at": null
    }
  ]
}
```

### Consultar um token

**`GET /api/tokens/:id` · `200 OK`**

O parâmetro de rota `id` é o UUID do token. A resposta informa sua disponibilidade e, se estiver ocupado, os dados da utilização ativa. A requisição não tem body. Um UUID inválido retorna `400` com `Invalid token ID`. Um token inexistente retorna `404` com `Token not found`.

```bash
# Cole o token_id retornado pela alocação e pressione Enter.
read -r TOKEN_ID
curl -sS "$BASE_URL/api/tokens/$TOKEN_ID" -H 'Accept: application/json'
```

```json
{
  "data": {
    "id": "7ab6cbd0-df60-4d67-a9ac-ea747c7e9120",
    "available": false,
    "user_id": "78c6a6cb-377d-466b-8393-4f24c76109db",
    "allocated_at": "2026-01-01T12:00:00.000000Z",
    "expires_at": "2026-01-01T12:02:00.000000Z"
  }
}
```

### Consultar o histórico

**`GET /api/tokens/:token_id/usages` · `200 OK`**

O parâmetro de rota `token_id` é o UUID do token. Retorna todos os usos registrados, do mais recente ao mais antigo, ou `{"data":[]}` se o token nunca tiver sido usado. A requisição não tem body. Um UUID inválido retorna `400` com `Invalid token ID`. Um token inexistente retorna `404` com `Token not found`.

```bash
curl -sS "$BASE_URL/api/tokens/$TOKEN_ID/usages" -H 'Accept: application/json'
```

```json
{
  "data": [
    {
      "id": "29cc93a2-a468-42b7-8e35-f92333475e78",
      "token_id": "7ab6cbd0-df60-4d67-a9ac-ea747c7e9120",
      "user_id": "78c6a6cb-377d-466b-8393-4f24c76109db",
      "allocated_at": "2026-01-01T12:00:00.000000Z",
      "expires_at": "2026-01-01T12:02:00.000000Z",
      "released_at": null
    }
  ]
}
```

### Liberar todos os tokens ocupados

**`POST /api/tokens/release-all` · `200 OK`**

Encerra todos os usos abertos, incluindo os expirados que ainda aguardam processamento, e retorna quantos registros foram atualizados. Se o pool estiver inicializado e não houver usos abertos, retorna `released_count: 0`. A requisição não tem parâmetros de rota nem body. Um pool vazio retorna `503` com `Token pool is not initialized`.

```bash
curl -sS -X POST "$BASE_URL/api/tokens/release-all" -H 'Accept: application/json'
```

```json
{
  "data": {
    "released_count": 1
  }
}
```

Consulte novamente o token e o histórico para ver a disponibilidade restaurada e o `released_at` preenchido.

### Respostas de erro

Os erros têm o campo `errors.detail`. O exemplo abaixo corresponde a um UUID de token válido que não existe.

```json
{"errors":{"detail":"Token not found"}}
```

Para falhas de changeset (`422`), a resposta também inclui as mensagens por campo em `errors.fields`.

```json
{
  "errors": {
    "detail": "Validation failed",
    "fields": {
      "token_id": ["does not exist"]
    }
  }
}
```

A API negocia JSON. O Phoenix retorna `406 Not Acceptable` para um cabeçalho `Accept` incompatível e `400 Bad Request` para JSON malformado.

## Modelo de dados

```mermaid
erDiagram
    tokens ||--o{ token_usages : registra
    tokens {
        uuid id PK
        timestamp inserted_at "Obrigatório, precisão de microssegundos"
    }
    token_usages {
        uuid id PK
        uuid token_id FK "Obrigatório"
        uuid user_id "Obrigatório"
        timestamp allocated_at "Obrigatório, precisão de microssegundos"
        timestamp expires_at "Obrigatório, precisão de microssegundos"
        timestamp released_at "Nulo enquanto o uso estiver aberto"
    }
```

A tabela `tokens` representa os 100 recursos permanentes. Cada alocação cria um registro em `token_usages`. Ao encerrar o uso, a aplicação preenche `released_at` e preserva a linha para consultas futuras. O `user_id` identifica o usuário informado pelo cliente. O gerenciamento de contas fica fora do escopo da API.

A chave estrangeira `token_id` impede usos de tokens inexistentes e restringe a exclusão de tokens referenciados. A constraint `valid_expiration` exige `expires_at > allocated_at`. O índice único parcial `unique_open_token_usage` admite no máximo um uso com `released_at IS NULL` por token. A disponibilidade é calculada a partir da ausência de um uso aberto com `expires_at > now`.

## Arquitetura

```text
lib/
├── token_manager/
│   ├── contexts/
│   ├── data/
│   │   ├── repositories/tokens/
│   │   └── schemas/
│   ├── workers/
│   ├── application.ex
│   └── repo.ex
└── token_manager_web/
    ├── controllers/
    └── router.ex
priv/repo/
├── migrations/
└── seeds.exs
test/
├── token_manager/
└── token_manager_web/
```

O router encaminha a requisição ao controller, que valida a entrada HTTP e chama um contexto. Os contextos concentram regras de negócio e limites das transações. Os repositories executam consultas Ecto compostas pelos módulos de query, enquanto os schemas representam os dados e seus changesets. Na volta, os módulos JSON serializam os resultados, e o `FallbackController` converte falhas de domínio em respostas HTTP. O worker reutiliza o contexto para processar expirações.

## Concorrência e consistência

Duas alocações concorrentes poderiam escolher o mesmo token ao observar o mesmo estado. Para coordenar as escritas, alocação, liberação de expirados e liberação em massa executam em transações e bloqueiam a mesma linha permanente de `tokens`, escolhida pelo menor UUID. A consulta usa `ORDER BY id ASC LIMIT 1 FOR UPDATE`. Se outra transação já tiver o lock, o PostgreSQL faz a próxima aguardar até o commit ou rollback. O token escolhido para sincronização participa normalmente do pool.

A alocação calcula a hora de referência após adquirir o lock. Na mesma transação, encerra usos expirados, seleciona um token e grava o novo uso. Se a gravação falhar depois de encerrar uma utilização para realocar seu token, o rollback desfaz esse encerramento. O índice único parcial também protege a regra de um uso aberto por token no banco.

Como ainda não existe uma linha permanente no primeiro seed, a inicialização adquire `SHARE ROW EXCLUSIVE` na tabela `tokens` antes de contar e inserir. Duas inicializações aguardam uma à outra. Após o primeiro commit, a próxima observa os 100 tokens já inseridos e conserva seus IDs. Uma contagem diferente de zero ou 100 aborta o seed.

A troca é serializar as escritas de utilização por uma seção crítica curta, com um único ponto de coordenação para o pool de 100 tokens. As consultas de disponibilidade podem rodar sem esse lock.

## Ciclo de vida e expiração

1. Um token sem uso ativo está disponível.
2. A alocação grava `allocated_at` e define `expires_at` para 120 segundos depois.
3. O uso fica ativo enquanto `released_at` estiver nulo e o prazo ainda não tiver vencido.
4. Ao vencer, o token já aparece como disponível nas consultas. O próximo processamento registra a liberação em `released_at`. A realocação e a liberação em massa também preenchem esse campo ao encerrar um uso.
5. A próxima alocação cria outra linha de histórico para o mesmo token.

O worker é um `GenServer` na árvore de supervisão da aplicação. Ele agenda a próxima verificação com intervalo de **1.000 ms** depois de concluir o ciclo atual. O horário registrado em `released_at` pode ficar depois de `expires_at`. O próprio fluxo de alocação também encerra usos expirados antes de reutilizar um token.

## Testes

O alias `mix test` cria o banco `token_manager_test` se precisar e aplica as migrations. Os testes preparam seus próprios dados. Para o arquivo de concorrência, use um banco de testes dedicado e vazio. Ele usa conexões independentes, commits reais e `pg_blocking_pids` para confirmar a espera pelos locks, e limpa os dados ao terminar.

```bash
mix test
mix test test/token_manager_web/controllers/token_usage_controller_test.exs
mix test test/token_manager/contexts/tokens_concurrency_test.exs
mix test --cover
```

A suíte cobre changesets, integridade do banco, inicialização do pool, alocação e realocação, rollback, expiração supervisionada e os cinco endpoints. O relatório HTML de cobertura é gerado em `cover/`.
