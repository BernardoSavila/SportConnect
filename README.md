<div align="center">

<img src="apps/mobile/assets/images/logo.png" alt="SportConnect" width="90" />

# SportConnect

**A tua equipa, sempre ligada.**

Gestão de equipas desportivas amadoras: comunicação, calendário, presenças e
evolução do atleta, numa única aplicação.

[![CI](https://github.com/BernardoSavila/SportConnect/actions/workflows/ci.yml/badge.svg)](https://github.com/BernardoSavila/SportConnect/actions/workflows/ci.yml)
![Tests](https://img.shields.io/badge/testes-124%20passed-2DD4BF)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Node](https://img.shields.io/badge/Node.js-20-339933?logo=node.js&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8-4479A1?logo=mysql&logoColor=white)
![License](https://img.shields.io/badge/licença-MIT-lightgrey)

<img src="docs/screenshots/preview.png" alt="Capturas de ecrã da aplicação" width="100%" />

</div>

---

## Sobre o projeto

Muitas equipas amadoras gerem-se entre grupos de mensagens, folhas de cálculo e
calendários separados. O SportConnect junta tudo isto num só lugar, com três perfis:

| Perfil | O que faz |
|---|---|
| **Atleta** | Confirma presenças, acompanha o calendário, comunica com a equipa e consulta a sua evolução (estatísticas, conquistas, ranking). |
| **Treinador** | Cria e gere eventos, publica avisos e sondagens, regista estatísticas de jogo e atribui pontos. |
| **Admin** | Supervisiona a equipa, gere o plantel e os convites, mantém o histórico de treinadores e gera relatórios. |

Projeto académico da Licenciatura em Engenharia Informática (IPCB/ESTCB).

## Funcionalidades

- **Eventos e presenças:** treinos e jogos, confirmação de presença com lista de espera
  automática, calendário pessoal e exportação para `.ics`.
- **Comunicação em tempo real:** chat de equipa e mensagens privadas (texto, imagem e áudio).
- **Comunidade:** feed de avisos com imagem e gostos, sondagens e publicações fixadas.
- **Gamificação:** pontos por assiduidade, ranking da equipa, conquistas e metas.
- **Gestão da equipa (Admin):** convites por email, ativação e desativação de contas,
  histórico de treinadores, auditoria de ações e relatórios em PDF.
- **Conta:** registo com código de convite ou criação de equipa, recuperação de password
  por código, e perfil com foto.

## Arquitetura

```
┌─────────────────────┐   HTTPS / JSON    ┌───────────────────────────┐
│     App móvel        │ ────────────────▶ │        API REST            │
│  Flutter · Dart      │ ◀──────────────── │  Node.js · TypeScript      │
│  Provider            │    Socket.io      │  Express · JWT · Sequelize │
└─────────────────────┘ ◀═══════════════▶ └─────────────┬─────────────┘
                              tempo real                 │
                                                         ▼
                                                ┌─────────────────┐
                                                │     MySQL 8      │
                                                └─────────────────┘
```

| Camada | Tecnologias |
|---|---|
| **App** | Flutter (Dart), Provider, `webview_flutter`, `image_picker`, `record`, `audioplayers` |
| **API** | Node.js, TypeScript, Express, Sequelize, Socket.io, JWT, bcrypt, multer, nodemailer |
| **Dados** | MySQL 8 (Docker em desenvolvimento) · SQLite em memória (testes) |
| **Qualidade** | Jest + Supertest (124 testes), ESLint, GitHub Actions |

A arquitetura e as decisões técnicas estão descritas em [`docs/architecture.md`](docs/architecture.md).

## Estrutura do repositório

```
SportConnect/
├── apps/
│   ├── mobile/          # App Flutter (Android, iOS e macOS)
│   └── server/          # API Node.js + TypeScript
├── infra/               # Docker Compose (MySQL + Adminer)
├── docs/                # Arquitetura, requisitos, OpenAPI, testes, base de dados
└── .github/workflows/   # Integração contínua
```

## Como correr o projeto

**Pré-requisitos:** Docker, Node.js 20+, Flutter 3.x.

### 1. Base de dados

```bash
cd infra
docker compose up -d
```

O MySQL fica em `localhost:3306` com o esquema e os dados de exemplo carregados.
O [Adminer](http://localhost:8080) permite inspecionar a base de dados
(servidor `db`, utilizador `root`, password `root`).

### 2. API

```bash
cd apps/server
cp .env.example .env
npm install
npm run dev
```

A API fica em `http://localhost:3000` (`GET /health` confirma que está a correr).

### 3. App

```bash
cd apps/mobile
flutter pub get
flutter run
```

Por omissão, a app liga-se a `localhost:3000` (macOS, iOS e web) e a `10.0.2.2:3000`
no emulador Android. Para um dispositivo físico, altera o `baseUrl` em
`lib/services/api_service.dart` para o IP do computador que corre a API.

### Contas de teste

Password de todas: `Password123`

| Email | Papel |
|---|---|
| `admin@sportconnect.pt` | Admin |
| `coach@sportconnect.pt` | Treinador |
| `atleta1@sportconnect.pt` | Atleta |
| `atleta2@sportconnect.pt` | Atleta |

Código de convite da equipa de teste: `SPORT1`.

## Testes

```bash
cd apps/server
npm test
```

**124 testes em 15 suites**, a correr sobre SQLite em memória (não precisam do Docker).
Cobrem autenticação, equipas, eventos, chat, gamificação, sondagens, publicações e o
painel de Admin. A estratégia completa, incluindo testes exploratórios e de segurança,
está em [`docs/testing/README.md`](docs/testing/README.md).

## Documentação

| Documento | Conteúdo |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | Arquitetura e justificação das escolhas técnicas |
| [`docs/requirements.md`](docs/requirements.md) | Requisitos e histórias de utilizador |
| [`docs/openapi.yaml`](docs/openapi.yaml) | Especificação da API (OpenAPI 3) |
| [`docs/db/`](docs/db) | Esquema SQL, dados de exemplo e diagrama ER |
| [`docs/firebase-notifications.md`](docs/firebase-notifications.md) | Estado das notificações push |

## Roadmap

- [ ] Notificações push (Firebase Cloud Messaging)
- [ ] Testes automatizados da app (`flutter test`)
- [ ] Migrações de base de dados (em vez de `sequelize.sync()`)
- [ ] Revisão de segurança do cadastro por código de equipa
- [ ] Suporte a várias equipas por Admin

## Autores

**Bernardo Ávila** · **Gabriel Inácio**
Licenciatura em Engenharia Informática — Instituto Politécnico de Castelo Branco

## Licença

Distribuído sob a licença MIT. Ver [`LICENSE`](LICENSE).
