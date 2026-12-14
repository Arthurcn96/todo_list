<p align="center">
  <img src="assets/images/app_icon.png" width="110" height="110" alt="Todo List Logo" style="border-radius: 24px;" />
</p>

<h1 align="center">Todo List</h1>

<p align="center">
  <strong>Aplicativo de gerenciamento de tarefas moderno, fluido e imersivo construído em Flutter.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Platform" />
  <img src="https://img.shields.io/badge/Status-Concluído-success?style=for-the-badge" alt="Status" />
</p>

---

## Demonstração

<div align="center">
  <table>
    <tr>
      <td align="center" width="25%">
        <img src="screenshots/screen1.jpg" alt="Área Pessoal" />
        <br />
        <sub><b>Área Pessoal (Home)</b></sub>
      </td>
      <td align="center" width="25%">
        <img src="screenshots/screen2.jpg" alt="Detalhes Pessoal" />
        <br />
        <sub><b>Lista & Reordenação</b></sub>
      </td>
      <td align="center" width="25%">
        <img src="screenshots/screen3.jpg" alt="Área Trabalho" />
        <br />
        <sub><b>Área de Trabalho</b></sub>
      </td>
      <td align="center" width="25%">
        <img src="screenshots/screen4.jpg" alt="Detalhes Trabalho" />
        <br />
        <sub><b>Check Temático & Gestão</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Principais Funcionalidades

- **Áreas de Trabalho Personalizadas:**
  - Áreas nativas de *Pessoal* e *Trabalho*, além de permitir criar **novas áreas dinâmicas** ilimitadas.
  - Seletor com preview em tempo real: escolha nome, ícones e gradientes de cores exclusivas para cada área.
  - Cada área possui suas próprias pastas e persistência independente.

- **Design Imersivo & Fluido:**
  - Execução em tela cheia total (`immersiveSticky`) sem barras de topo genéricas.
  - Gradiente de fundo com interpolação de cores em tempo real durante o gesto horizontal de deslize (*swipe*).
  - Cards brancos flutuantes com sombras suaves em camadas (*layered drop shadow*).

- **Navegação Gestual Inteligente:**
  - *Swipe* horizontal em qualquer lugar da tela transita entre as áreas de trabalho.
  - Alternância de pastas no card via botões nos cantos inferiores (`‹` e `›`).
  - Arraste vertical para cima no card para abrir a visão detalhada com transição de expansão sem duplicidade de rotas.

- **Tarefas & Sincronização Visual:**
  - Indicadores de checkmark sincronizados dinamicamente com a paleta de cores da área ativa.
  - Reordenação intuitiva de tarefas com *drag-and-drop*.
  - Ao fechar a pasta, tarefas concluídas são organizadas automaticamente para o final.

- **Privacidade Instantânea:**
  - Opção *"Esconder tarefas"* no menu de opções aplica um efeito blur suave em tempo real sobre os títulos e checks.

- **Persistência Local 100% Offline:**
  - Todas as tarefas, pastas, áreas personalizadas e perfil do usuário são salvos localmente via `SharedPreferences`.

- ** Backup Completo:**
  - Exporte tudo em um único `.zip`: tarefas, pastas, áreas, cores, nome e foto.
  - Importe o arquivo para restaurar o app em outro aparelho ou recuperar um estado anterior.

---

## Tecnologias Utilizadas

* **Framework:** [Flutter](https://flutter.dev/) (Channel stable)
* **Linguagem:** [Dart](https://dart.dev/)
* **Tipografia:** [Google Fonts (Poppins)](https://pub.dev/packages/google_fonts)
* **Persistência Local:** [shared_preferences](https://pub.dev/packages/shared_preferences)
* **Seleção de Imagens:** [image_picker](https://pub.dev/packages/image_picker)
* **Arquivos e Backup:** [file_picker](https://pub.dev/packages/file_picker) e [archive](https://pub.dev/packages/archive)
* **Ícones:** Cupertino Icons & Material Icons

---

## Como Executar o Projeto

### Pré-requisitos
* [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado e configurado na versão `>= 3.0.0`.
* Um dispositivo Android plugado via USB com Depuração ativada (ou emulador Android).

### Passo a passo

1. **Clone este repositório:**
   ```bash
   git clone https://github.com/Arthurcn96/todo_list.git
   cd todo_list
   ```

2. **Instale as dependências:**
   ```bash
   flutter pub get
   ```

3. **Execute no dispositivo conectado:**
   ```bash
   flutter run
   ```

---

## Como Gerar o APK de Produção

Para gerar os pacotes APK finais para instalação:

* **APK Otimizado e Leve (Recomendado):**
  ```bash
  flutter build apk --split-per-abi
  ```
  *Os arquivos serão gerados em `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.*

* **APK Único Universal:**
  ```bash
  flutter build apk --release
  ```

---

## Licença

Este projeto é desenvolvido para fins de aprendizado e portfólio pessoal. Sinta-se à vontade para clonar, estudar e utilizar como referência.

---

<p align="center">
  Desenvolvido com 💙 por <b>Arthur</b>
</p>
