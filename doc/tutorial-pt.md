# Tutorial do ExpandTeX 0.5.1

## 1. O que é o ExpandTeX

O ExpandTeX é um pacote LaTeX para textos científicos e matemáticos densos: os detalhes (demonstrações, observações longas, cálculos) ficam em trechos expansíveis dentro de caixas, e a numeração de páginas sempre segue o PDF totalmente expandido.

De um único arquivo `.tex` saem quatro produtos:

| Saída | O que contém |
| --- | --- |
| PDF expandido (`doc.pdf`) | Todo o texto, com os detalhes abertos. É a referência de numeração. |
| PDF recolhido (`doc-collapsed.pdf`) | Cada detalhe vira um rótulo com o intervalo de páginas do PDF expandido. |
| PDF marcado (`doc-marked.pdf`) | Misto: cada trecho mantém o seu estado (`open` ou `closed`). |
| HTML (`doc.html`) | Página interativa com `<details>`, marcadores de página, busca e navegação. |

Tudo no pacote é em inglês: comandos, chaves, valores de opções e as mensagens impressas. Os textos impressos nos PDFs existem em inglês, espanhol, francês, alemão, italiano e português.

## 2. Instalação

O ExpandTeX não exige instalação global: basta copiar os arquivos para a pasta do seu documento. Você precisa de uma distribuição TeX com **LuaLaTeX** (MiKTeX, TeX Live ou MacTeX). Python e Node não são necessários; o conversor HTML e o script de build rodam com `texlua`, que já vem com a distribuição.

### Arquivos do pacote

| Arquivo | Para que serve | Obrigatório |
| --- | --- | --- |
| `expandtex.sty` | O pacote | Sim |
| `expandtex.lua` | Paginação e desenho das molduras (fica ao lado do `.sty`) | Sim |
| `expandtex-build.lua`, `build.sh` | Script que roda as compilações na ordem certa | Recomendado; obrigatório para gerar o HTML |
| `expandtex-html*.lua`, `expandtex-html.css`, `expandtex-html.js` | Conversor HTML | Só para HTML |
| `katex/` | KaTeX 0.16.11 para as fórmulas do HTML | Só para HTML |
| `example.tex`, `tests/` | Exemplos e testes | Não |
| `EDITORS.md` | Receitas para TeXmaker, latexmk e VS Code | Não |

### Passo a passo no Windows (MiKTeX + TeXmaker)

1. Instale o MiKTeX e o TeXmaker.
   - No MiKTeX, deixe ligada a instalação automática de pacotes ("Always install missing packages").
2. Descompacte `expandtex-0.5.1.zip` em uma pasta.
   - Exemplo: `C:\textos\expandtex`.
   - Na raiz do ZIP ficam o pacote, o `README.md` e o `example.tex`.
3. Coloque seus documentos nessa pasta.
   - Ou copie para a pasta de cada documento os arquivos da lista "Quais arquivos precisam estar na pasta do `.tex`" (mais abaixo): 2 arquivos para gerar só os PDFs; 12 arquivos e a pasta `katex/` para gerar também o HTML.
4. Configure o TeXmaker para compilar com LuaLaTeX. O TeXmaker usa o PdfLaTeX por padrão.
   - Confira o comando do LuaLaTeX:
     - Abra o menu **Opções**.
     - Clique em **Configurar o TeXmaker**.
     - Abra a aba **Comandos**.
     - Procure o campo **LuaLaTeX**.
     - Serve: `lualatex -interaction=nonstopmode %.tex`
     - Serve também: `lualatex -synctex=1 -interaction=nonstopmode %.tex` (o `-synctex=1` liga a navegação entre o texto e o PDF).
     - Se o campo estiver vazio, digite uma das duas linhas.
   - Escolha o LuaLaTeX na compilação rápida:
     - Ainda em **Configurar o TeXmaker**, abra a aba **Compilação rápida**.
     - Marque **LuaLaTeX + Ver PDF**.
     - Se essa opção não aparecer, marque **Comando do usuário**.
     - No campo ao lado, digite: `lualatex -interaction=nonstopmode %.tex`
     - Clique em **OK**.
   - Para compilar:
     - Menu **Ferramentas → LuaLaTeX**, ou
     - o seletor ao lado do botão ▶ da barra de ferramentas, escolhendo **LuaLaTeX**.
   - Para ver o PDF:
     - Menu **Ferramentas → Ver PDF**.
   - Se aparecer "lualatex não encontrado":
     - Abra o Prompt de Comando.
     - Digite `lualatex --version`.
     - Se der erro, o MiKTeX não está no PATH.
     - Reinstale o MiKTeX para todos os usuários, ou informe o caminho completo do `lualatex.exe` no campo do comando.
   - Os nomes dos menus variam entre versões e idiomas do TeXmaker.
5. Teste com o arquivo `example.tex`.
   - Ele vem no ZIP, junto com os arquivos do pacote.
   - Abra o arquivo no TeXmaker.
   - Compile com LuaLaTeX duas vezes (a primeira grava as páginas, a segunda as usa).
   - Veja o PDF em **Ferramentas → Ver PDF** (arquivo `example.pdf`).
   - Resultado esperado: `example.pdf`, com 2 páginas e sem erros.
6. Para gerar os três PDFs e o HTML de uma vez, crie os comandos do ExpandTeX (próxima subseção).
   - Ou rode no terminal: `texlua expandtex-build.lua example`.

### Comandos do ExpandTeX no TeXmaker

**Como funciona a compilação rápida (sem esses comandos):**

- Cada compilação gera **um** PDF.
- Qual PDF sai depende da linha `\usepackage[output=...]{expandtex}` no seu `.tex`.
- O expandido recebe o nome do arquivo; os outros dois levam um sufixo:
  - `output=expanded` gera `documento.pdf`.
  - `output=collapsed` gera `documento-collapsed.pdf`.
  - `output=marked` gera `documento-marked.pdf`.
- Por isso um PDF não sobrescreve o outro, e você não precisa copiar nem renomear nada.

**Como gerar os três PDFs só com a compilação rápida:**

1. No `.tex`, escreva `output=expanded`.
2. Compile duas vezes.
3. Troque para `output=collapsed`.
4. Compile duas vezes.
5. Troque para `output=marked`.
6. Compile duas vezes.

**Regras importantes:**

- Compile sempre o **expandido primeiro**.
- Ele grava as páginas em `documento.expx`.
- Os PDFs recolhido e marcado usam esse arquivo para os números de página.
- Se você editar o texto, compile o expandido de novo antes dos outros.
- Se o `documento.expx` não existir, o recolhido e o marcado saem com um aviso explicando o que fazer.

**Os comandos abaixo evitam tudo isso:**

- Cada comando faz as compilações na ordem certa.
- O PDF expandido é sempre gerado primeiro, mesmo se você pedir só o recolhido ou o marcado.
- Eles não dependem do `output=` do arquivo.

Para criar os comandos:

1. Abra o menu **Usuário**.
   - No comando, o `%` é o nome do arquivo sem extensão.
2. Clique em **Comandos do usuário**.
3. Clique em **Editar comandos do usuário**.
4. Para cada linha da tabela, preencha o nome e o comando.
5. No comando, o `%` é o nome do arquivo sem extensão.

O TeXmaker aceita só 5 comandos do usuário. Crie estes 5:

| Nº | Nome no menu | Comando |
| --- | --- | --- |
| 1 | ExpandTeX: tudo (3 PDFs + HTML) | `texlua "expandtex-build.lua" "%"` |
| 2 | ExpandTeX: PDF recolhido | `texlua "expandtex-build.lua" "%" collapsed` |
| 3 | ExpandTeX: PDF marcado | `texlua "expandtex-build.lua" "%" marked` |
| 4 | ExpandTeX: só HTML (arquivo único) | `texlua "expandtex-build.lua" "%" html` |
| 5 | ExpandTeX: só HTML (em pasta) | `texlua "expandtex-build.lua" "%" html --folder` |

Por que estes 5:

- O comando 1 gera tudo de uma vez.
- Os comandos 2 e 3 geram um PDF cada.
- Os comandos 4 e 5 geram só o HTML.
- O expandido é sempre compilado primeiro, mesmo nos comandos 2, 3, 4 e 5.
- Por isso o `documento.pdf` (expandido) já sai em todos eles, e não precisa de comando só para ele.
- Para outras combinações, rode no terminal, por exemplo: `texlua expandtex-build.lua documento collapsed marked`.

Para executar:

1. Abra o menu **Usuário → Comandos do usuário**.
2. Escolha o item desejado.
3. O script imprime uma linha por saída, com passagens, erros e avisos do ExpandTeX.
4. Se houver erro, veja o arquivo `documento.log`.

### Outros editores

- **TeXstudio:** *Opções → Configurar → Comandos → Comandos do usuário*, com a mesma linha de comando (o nome do arquivo é `?me`, conforme a sua versão).
- **VS Code (LaTeX Workshop):** uma ferramenta `{ "name": "expandtex", "command": "texlua", "args": ["expandtex-build.lua", "%DOCFILE%"] }` e uma receita que a use.
- **latexmk:** gera uma saída por vez, por exemplo `latexmk -lualatex "\def\expxoutput{expanded}\input{doc}"`. O expandido vem primeiro e deve ser repetido depois de cada edição; o script de build faz isso sozinho.

O arquivo `EDITORS.md`, no pacote, traz as mesmas receitas.

### Verificar a instalação

```
texlua tests/run-tests.lua
```

Compila os documentos de teste em `tests/_work` e confere páginas, caixas, seções e marcadores do HTML. O resultado esperado termina em `92 checks, 0 failed`.

### Linux e macOS

Copie os arquivos para a pasta do documento e rode `texlua expandtex-build.lua documento` ou `./build.sh documento`. Verifique a instalação com `lualatex --version` e `texlua --version`.

**Quais arquivos precisam estar na pasta do `.tex`.**

Para gerar só os PDFs:

- `expandtex.sty`
- `expandtex.lua`

Para gerar os PDFs e o HTML, acrescente:

- `expandtex-build.lua`
- `expandtex-html.lua`
- `expandtex-html-dom.lua`
- `expandtex-html-env.lua`
- `expandtex-html-pages.lua`
- `expandtex-html-render.lua`
- `expandtex-html-svg.lua`
- `expandtex-html-tex.lua`
- `expandtex-html.css`
- `expandtex-html.js`
- a pasta `katex/` (fórmulas do HTML)

Sem a pasta `katex/`, o HTML sai, mas as fórmulas não são renderizadas, a menos que você use a opção `--cdn` (as fórmulas são carregadas da internet quando a página é aberta).

### Instalação permanente (opcional)

Para usar o pacote em qualquer documento, copie `expandtex.sty` e `expandtex.lua` para uma pasta de texto local (no MiKTeX, uma raiz definida em *Settings → Directories*, em `tex/latex/expandtex`) e atualize o banco de nomes de arquivos (*Refresh FNDB*). Os scripts de build e o conversor continuam sendo chamados pelo caminho onde estiverem.

### Ferramentas opcionais para o HTML

As fórmulas e figuras simples funcionam sem nada extra. Para figuras TikZ/PDF ou fórmulas em SVG, o conversor usa `latex` + `dvisvgm` ou `pdflatex` + `pdftocairo`, que já acompanham as distribuições TeX comuns. Sem eles o HTML sai com um aviso e um marcador no lugar da figura.

## 3. Primeiro documento

Um documento mínimo precisa de três coisas: carregar o pacote, abrir uma caixa (`expbox`) e marcar um ambiente com `exptype`.

```latex
\documentclass{article}
\usepackage{amsthm,lipsum}
\usepackage[output=expanded]{expandtex}
\newtheorem{theorem}{Theorem}

\begin{document}
\begin{expbox}
  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$. \lipsum[1-5]
  \end{proof}
\end{expbox}
\end{document}
```

O que acontece:

1. O `expbox` desenha uma moldura em volta do conteúdo, mesmo atravessando páginas.
2. O enunciado do teorema, sem `exptype`, aparece sempre.
3. A demonstração, com `exptype`, é um trecho expansível: no PDF expandido aparece inteira; no recolhido vira uma linha de rótulo com o título, o intervalo de páginas do expandido e uma contagem aproximada.

### Sem e com o recurso ativado

O documento é o mesmo. Muda só a linha do `proof`.

**Sem o recurso (ambiente comum):**

```latex
\begin{proof}
  The cosets $gH$ partition $G$. \lipsum[1-5]
\end{proof}
```

- O `proof` é texto normal da caixa.
- Ele aparece inteiro, em qualquer PDF gerado.
- Por isso a imagem abaixo mostra um único PDF: o resultado é o mesmo nas três saídas.
- Nos PDFs recolhido e marcado, a caixa não mostra rótulo, porque não há nada oculto nela.

![Sem exptype: a demonstração aparece inteira no PDF](img/pt/image1.png)

**Com o recurso (`exptype`):**

```latex
\begin{proof}[{Full proof}, exptype]
  The cosets $gH$ partition $G$. \lipsum[1-5]
\end{proof}
```

- No PDF expandido, a demonstração aparece inteira (2 páginas neste exemplo).
- No PDF recolhido, ela vira uma linha: "Full proof: pages 1-2 of the expanded version (approx. 2 collapsed)".
- No PDF marcado, ela também fica recolhida, porque não tem `state=open`.
- O rótulo da caixa, no topo e no rodapé, mostra as páginas do expandido.
- Os textos dos rótulos saem em inglês por padrão. Para mudar, veja a seção 7.

**Código completo do exemplo** (o mesmo para os três PDFs; muda só o `output=`):

```latex
\documentclass{article}

\usepackage{amsthm,lipsum}
\usepackage[output=expanded]{expandtex}   % troque por collapsed ou marked

\newtheorem{theorem}{Theorem}

\begin{document}

\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$. \lipsum[1-5]
  \end{proof}

\end{expbox}

\end{document}
```

**Efeito com `output=expanded`** (arquivo `documento.pdf`):

```latex
\usepackage[output=expanded]{expandtex}
```

![PDF expandido: a demonstração aparece inteira dentro da caixa](img/pt/image2.png)

**Efeito com `output=collapsed`** (arquivo `documento-collapsed.pdf`):

```latex
\usepackage[output=collapsed]{expandtex}
```

![PDF recolhido: a demonstração vira uma linha de rótulo](img/pt/image3.png)

**Efeito com `output=marked`** (arquivo `documento-marked.pdf`):

```latex
\usepackage[output=marked]{expandtex}
```

![PDF marcado: a demonstração, sem state=open, fica recolhida](img/pt/image4.png)

Para ver o efeito de `state=open` no PDF marcado, altere uma única linha do código completo acima.

Procure esta linha (a que abre a demonstração):

```latex
\begin{proof}[{Full proof}, exptype]
```

Troque essa linha por esta (só foi acrescentado `, state=open`):

```latex
\begin{proof}[{Full proof}, exptype, state=open]
```

O resto do código continua igual.

O PDF marcado passa a mostrar a demonstração inteira, enquanto o recolhido continua com o rótulo.

### O que o `state` muda em cada PDF

Mexer no `state` também produz resultados, mas com duas regras:

- O `state` vale só para o trecho onde ele está escrito.
- Ele não muda os outros trechos nem o resto do documento.
- Quem decide o resultado final é o tipo de PDF que você mandou gerar (`output=`).
- Ou seja: a preferência é dada ao tipo de arquivo, e o `state` só vale onde o tipo permite.

| Tipo de PDF (`output=`) | `state=open` | `state=closed` ou sem `state` |
| --- | --- | --- |
| `expanded` | Aberto (o `state` é ignorado) | Aberto (o `state` é ignorado) |
| `collapsed` | Fechado, com um aviso na compilação | Fechado |
| `marked` | **Aberto** | Fechado |

Resumo:

- No expandido, tudo aparece aberto, qualquer que seja o `state`.
- No recolhido, tudo aparece fechado, qualquer que seja o `state`.
- No marcado, cada trecho segue o seu próprio `state`.
- Por isso o `state` só faz diferença visual no PDF marcado (e no HTML, que começa com os trechos no estado indicado).

### Compilar

Compile com **LuaLaTeX** duas vezes (a primeira grava as páginas em `doc.expx`; a segunda usa esses dados). Para obter todas as saídas de uma vez:

```
texlua expandtex-build.lua documento
```

O script repete as passagens até os dados ficarem estáveis e gera `documento.pdf` (expandido), `documento-collapsed.pdf`, `documento-marked.pdf` e `documento.html`.

O arquivo `example.tex` do pacote mostra um documento completo funcionando; use-o como ponto de partida.

## 4. Caixas, trechos expansíveis e sintaxe

### Caixas

Uma **caixa** é uma região com moldura. Há duas formas de criá-la:

- **Explícita:** `\begin{expbox}[opções] ... \end{expbox}`.
- **Automática:** a opção de pacote `boxes={section,subsection}` transforma cada divisão do tipo indicado em uma caixa (valores: `chapter`, `section`, `subsection`, `subsubsection`). Títulos de `\tableofcontents`, listas de figuras/tabelas e bibliografia não abrem caixa.

**Caixa explícita:** você decide onde a caixa começa e termina.

```latex
\begin{expbox}[color=blue!60!black, background=blue!5]

  \begin{theorem}
    Every group of prime order is cyclic.
  \end{theorem}

\end{expbox}
```

Resultado:

![Caixa explícita azul com um teorema](img/pt/image5.png)

**Caixa automática por seção:** cada `\section` vira uma caixa. A opção vai no preâmbulo.

```latex
\usepackage[boxes={section}]{expandtex}
```

Resultado, com duas seções no documento:

![Cada seção dentro de uma caixa](img/pt/image6.png)

**Caixa automática em dois níveis:** seções e subseções viram caixas, uma dentro da outra.

```latex
\usepackage[boxes={section,subsection}]{expandtex}
```

Resultado, com uma seção que tem uma subseção:

![Seção e subseção em caixas aninhadas](img/pt/image7.png)

O que uma caixa pode conter:

- Texto, fórmulas e ambientes (teoremas, demonstrações etc.).
- Outras caixas, aninhadas.
- Figuras e tabelas flutuantes.
- Comandos como `\clearpage`.
- Quebras de página: o texto continua normalmente na folha seguinte.

**Caixas aninhadas:** uma caixa dentro de outra.

```latex
\begin{expbox}

  Text of the outer box.

  \begin{expbox}[style=dashed]
    Text of the inner box, dashed.
  \end{expbox}

\end{expbox}
```

Resultado:

![Caixa tracejada dentro de uma caixa](img/pt/image8.png)

### Como configurar uma caixa

As opções da caixa vão entre colchetes, logo depois de `\begin{expbox}`.

Cada opção tem o formato `chave=valor`.

Separe as opções com vírgula.

Você pode usar quantas opções quiser, na ordem que quiser.

Pode quebrar a linha dentro dos colchetes para ficar mais legível.

Exemplo com duas opções (cor da moldura e cor de fundo):

```latex
\begin{expbox}[color=blue!60!black,
               background=blue!5]

  Text of the box.

\end{expbox}
```

Resultado:

![Caixa com moldura azul-escura e fundo azul claro](img/pt/image9.png)

Regras de escrita:

- Cores usam a sintaxe do xcolor: `red`, `blue!60!black` (60% azul e 40% preto), `blue!5` (5% azul e 95% branco).
- Comprimentos levam unidade: `pt`, `mm`, `cm`, `em`, ou `\linewidth` (largura do texto), como em `0.7\linewidth`.
- Um valor que tem vírgula dentro vai entre chaves: `chave={valor, com vírgula}`.
- Opções de liga/desliga podem ser escritas sem valor: `border` equivale a `border=true`, e `hide-in-expanded` equivale a `hide-in-expanded=true`.

#### Regra 1: comprimentos levam unidade

Opções que medem um tamanho (`padding`, `margin`, `thickness`, `width` e outras) exigem a unidade escrita logo depois do número, sem espaço. As unidades mais usadas:

- `pt`: ponto tipográfico.
- `mm` e `cm`: milímetro e centímetro.
- `em`: largura da letra "M" da fonte atual.
- `\linewidth`: largura do texto. Escreva o número antes: `0.7\linewidth` é 70% da largura.

Em pontos:

```latex
\begin{expbox}[padding=12pt]
  Text of the box.
\end{expbox}
```

![Folga interna de 12pt](img/pt/image10.png)

Em milímetros (`5mm`) ou em centímetros (`0.5cm`). Os dois valem o mesmo e dão o mesmo resultado:

```latex
\begin{expbox}[padding=5mm]
  Text of the box.
\end{expbox}
```

![Folga interna de 5mm, igual a 0.5cm](img/pt/image11.png)

Em `em`, que acompanha o tamanho da letra (aqui, uma vez e meia a largura do "M"):

```latex
\begin{expbox}[padding=1.5em]
  Text of the box.
\end{expbox}
```

![Folga interna de 1.5em](img/pt/image12.png)

Em fração da largura do texto, com `\linewidth`:

```latex
\begin{expbox}[width=0.7\linewidth, align=center]
  Text of the box.
\end{expbox}
```

![Caixa com 70% da largura do texto, centralizada](img/pt/image13.png)

**Erro comum:** esquecer a unidade.

```latex
\begin{expbox}[padding=12]
```

O LaTeX para com a mensagem `Illegal unit of measure (pt inserted)`. Ele assume `pt` e continua, mas a compilação registra um erro. A correção é escrever `padding=12pt`.

#### Regra 2: valor com vírgula vai entre chaves

A vírgula separa uma opção da seguinte. Se o próprio valor tem vírgula, as chaves dizem ao LaTeX que a vírgula faz parte do valor. Um exemplo é a cor definida pelas partes de vermelho, verde e azul (sintaxe do xcolor, com as proporções 2, 1 e 4):

```latex
\begin{expbox}[color={rgb:red,2;green,1;blue,4}, thickness=1.5pt]
  Text of the box.
\end{expbox}
```

![Moldura com cor definida por rgb, com vírgulas entre chaves](img/pt/image14.png)

**Erro comum:** esquecer as chaves.

```latex
\begin{expbox}[color=rgb:red,2;green,1;blue,4]
```

O LaTeX lê `2;green` e `1;blue` como se fossem opções novas e responde `The key 'expandtex/box/2;green' is unknown`. A correção é colocar o valor inteiro entre chaves, como no exemplo acima.

O título de um trecho expansível segue a mesma ideia: `[{Full proof, step by step}, exptype]` (seção 4, "Trechos expansíveis").

#### Regra 3: opções de liga/desliga podem ficar sem valor

Uma opção que só aceita `true` ou `false` pode ser escrita só com o nome. Escrever o nome sozinho equivale a `=true`. (A opção `border` aceita também `yes` e `no`.)

Para ver a diferença, desligamos a moldura de todas as caixas no preâmbulo e ligamos de novo em duas caixas, uma com `border` e outra com `border=true`:

```latex
% preâmbulo
\expxconfig{border=false}

% documento
\begin{expbox}
  Without option: no frame (the preamble has border=false).
\end{expbox}

\begin{expbox}[border]
  With [border]: frame.
\end{expbox}

\begin{expbox}[border=true]
  With [border=true]: identical to the previous one.
\end{expbox}
```

![Sem opção: sem moldura. Com border e com border=true: moldura igual](img/pt/image15.png)

O mesmo vale para `hide-in-expanded`, que oculta a moldura só no PDF expandido. A caixa B usa o nome sozinho e a caixa C usa `=true`. As duas ficam iguais:

```latex
\begin{expbox}
  Box A: no option, frame everywhere.
\end{expbox}

\begin{expbox}[hide-in-expanded]
  Box B: [hide-in-expanded].
\end{expbox}

\begin{expbox}[hide-in-expanded=true]
  Box C: [hide-in-expanded=true].
\end{expbox}
```

![Caixas B e C sem moldura no PDF expandido e com moldura no recolhido e no marcado](img/pt/image16.png)

Para desligar uma opção que o preâmbulo ligou, escreva o valor: `border=false` ou `hide-in-expanded=false`.

Quando uma caixa cruza uma página, você escolhe se a moldura fica aberta ou se fecha e reabre na folha seguinte. Essa escolha é a opção `page-break`, explicada com exemplos na seção 6.

### Trechos expansíveis (`exptype`)

Qualquer ambiente conhecido recebe `exptype` na lista de opções opcionais e passa a ser expansível:

```latex
\begin{proof}[{Full proof, step by step}, exptype, state=open]
  ...
\end{proof}
```

| Pedaço | Significado |
| --- | --- |
| `{Full proof, step by step}` | Título entre chaves, sempre antes das opções; pode conter vírgulas. |
| `exptype` | Palavra solta (sem valor) que torna o ambiente expansível. |
| `state=open` ou `state=closed` | Estado no PDF marcado e no HTML. Padrão: `closed`. Só vale junto com `exptype`. |

Sem `exptype`, o ambiente é comum e o conteúdo entre colchetes é tratado como o título normal do LaTeX (`\begin{theorem}[Lagrange]`).

### Exemplos: cada parte do `exptype` isolada

Os exemplos usam uma caixa com um teorema e uma demonstração. Cada imagem mostra os três PDFs lado a lado: expandido, recolhido e marcado.

**Ambiente comum, sem `exptype`:** aparece igual nos três PDFs. O que vem entre colchetes é o título normal do LaTeX.

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

\end{expbox}
```

![Ambiente comum nos três PDFs](img/pt/image17.png)

Sem `exptype` não há nada oculto, então a caixa não mostra rótulo nos PDFs recolhido e marcado e fica igual nos três PDFs.

O rótulo da **caixa**, no topo e no rodapé, só aparece quando há algo oculto dentro dela. A linha do **trecho**, como em "Proof: page 1 of the expanded version...", só existe com `exptype`. Os dois aparecem nas imagens seguintes.

**Só `exptype`:** a demonstração fica expansível. No PDF recolhido ela vira uma linha de rótulo com o nome do ambiente ("Proof").

```latex
\begin{proof}[exptype]
  The cosets $gH$ partition $G$, and each has $|H|$ elements,
  so $|G|=[G:H]\,|H|$.
\end{proof}
```

![Demonstração com exptype](img/pt/image18.png)

**`exptype` com título entre chaves:** o título aparece no rótulo do trecho recolhido.

```latex
\begin{proof}[{Full proof}, exptype]
  ...
\end{proof}
```

![Demonstração com título](img/pt/image19.png)

**Título com vírgula:** as chaves protegem a vírgula do título.

```latex
\begin{proof}[{Full proof, step by step}, exptype]
  The cosets $gH$ partition $G$, and each has $|H|$ elements,
  so $|G|=[G:H]\,|H|$.
\end{proof}
```

![Título com vírgula](img/pt/image20.png)

**`state=open`:** o trecho aparece aberto no PDF marcado. No recolhido ele continua fechado (com um aviso na compilação).

```latex
\begin{proof}[{Full proof}, exptype, state=open]
  ...
\end{proof}
```

![Trecho com state=open](img/pt/image21.png)

**`state=closed`:** é o padrão, então o resultado é igual ao exemplo sem `state`.

```latex
\begin{proof}[{Full proof}, exptype, state=closed]
  ...
\end{proof}
```

![Trecho com state=closed](img/pt/image22.png)

**Ambiente próprio:** declare no preâmbulo com `\expxenv{nome}` para que ele aceite `exptype`.

```latex
% Preamble
\theoremstyle{remark}
\newtheorem{justification}{Justification}
\expxenv{justification}

% In the document
\begin{expbox}
  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{justification}[{Same size}, exptype]
    Multiplying by $g$ is a bijection from $H$ onto $gH$.
  \end{justification}
\end{expbox}
```

![Ambiente próprio com exptype](img/pt/image23.png)

### Exemplos: várias partes juntas

**Texto comum, um trecho aberto e um fechado na mesma caixa:**

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{First step}, exptype, state=open]
    The cosets $gH$ partition $G$.
  \end{proof}

  \begin{proof}[{Second step}, exptype]
    Each coset has $|H|$ elements, so $|G|=[G:H]\,|H|$.
  \end{proof}

\end{expbox}
```

![Três papéis numa caixa só](img/pt/image24.png)

**Duas caixas, cada uma com o seu trecho:**

```latex
\begin{expbox}
  \begin{proof}[{First part}, exptype, state=open]
    This part starts open in the marked PDF.
  \end{proof}
\end{expbox}

\begin{expbox}
  \begin{proof}[{Second part}, exptype]
    This part starts closed.
  \end{proof}
  Plain text of the second box, always visible.
\end{expbox}
```

![Duas caixas com trechos diferentes](img/pt/image25.png)

### Regras de sintaxe

Cada violação gera um **erro com instruções de correção**:

| Erro | Causa | Correção |
| --- | --- | --- |
| `outside a box` | `exptype` fora de uma caixa | Envolva o ambiente em `expbox` ou use `boxes=` |
| `does not take a value` | `exptype=algo` | Escreva só `exptype` |
| `"state" requires "exptype"` | `state=` sem `exptype` | Acrescente `exptype` |
| `Unknown option` | Opção desconhecida | Use `exptype` ou `state=`; título vai entre chaves |
| `Invalid value ... state` | `state=talvez` | Use `open` ou `closed` |
| `Environment ... not defined` | `\expxenv{nome}` de ambiente inexistente | Defina o ambiente antes |

### Ambientes conhecidos

theorem, lemma, proposition, corollary, definition, remark, example, proof, claim, conjecture, notation, property, fact, observation, exercise, problem, solution, note, axiom, assumption, hypothesis. Para qualquer outro, declare no preâmbulo: `\expxenv{meuambiente}` (o ambiente precisa existir).

### Três papéis, resumidos

- **Texto da caixa fora de `exptype`:** sempre aparece, em todos os PDFs.
- **Trecho `exptype`:** aparece inteiro no expandido, como rótulo no recolhido, e conforme o `state` no marcado.
- **Trecho com `state=open`:** no PDF recolhido ele é fechado mesmo assim (com um aviso); `output=collapsed` fecha tudo.

### Exemplos de como ficam as caixas

O exemplo abaixo tem duas caixas: uma criada pela seção (`boxes={section}`) e outra escrita à mão, tracejada, vermelha e com fundo rosa.

```latex
\documentclass{article}
\usepackage{amsthm}
\usepackage[output=expanded, boxes={section}]{expandtex}
\begin{document}

\section{Box created by the section}
Text of the section, inside an automatic box.
\begin{proof}[{Details of the section}, exptype]
Long details that only appear in the expanded PDF. Long details that only appear in the expanded PDF.
Long details that only appear in the expanded PDF. Long details that only appear in the expanded PDF.
\end{proof}

\begin{expbox}[style=dashed, color=red!60!black, background=red!5, padding=6pt]
Box written by hand, dashed, red, with a pink background.
\begin{proof}[{Order of an element}, exptype, state=open]
This part starts open.
\end{proof}
\begin{proof}[exptype]
This proof starts closed. This proof starts closed. This proof starts closed.
\end{proof}
\end{expbox}

\end{document}
```

Como cada PDF mostra esse documento:

![Caixa automática e caixa tracejada nos PDFs expandido, recolhido e marcado](img/pt/image26.png)

**PDF expandido:**

- As duas caixas aparecem com a moldura.
- Todos os trechos `exptype` aparecem abertos.
- Não há rótulos de páginas.

**PDF recolhido:**

- Cada trecho `exptype` vira uma linha de rótulo em itálico, por exemplo "Details of the section: page 1 of the expanded version (approx. 1 collapsed)".
- A demonstração com `state=open` também fica fechada (o pacote avisa na compilação).
- Cada caixa ganha um rótulo no topo e no rodapé, à direita: "Page 1 of the expanded version (approx. 1 collapsed)".

**PDF marcado:**

- A demonstração com `state=open` aparece aberta.
- A demonstração sem estado e os detalhes da seção ficam fechados.
- O rótulo da caixa mostra também os intervalos fechados: "(approx. 1 collapsed; closed: 1)".

**Caixas dentro de caixas:**

- Uma `expbox` pode conter outra `expbox`.
- Cada uma tem a sua própria moldura, cor e rótulo.
- Cada caixa consome um nível de lista do LaTeX (limite total de 6).
- Quando a caixa atravessa uma página, a moldura continua aberta e só as laterais seguem na página seguinte.

## 5. Opções do pacote e idiomas

As opções vão em `\usepackage[...]{expandtex}`:

| Opção | Valores | Padrão | Efeito |
| --- | --- | --- | --- |
| `output` | `expanded`, `collapsed`, `marked` | `expanded` | Qual PDF esta compilação produz |
| `boxes` | lista de `chapter`, `section`, `subsection`, `subsubsection` | nenhuma | Cria caixas automáticas nessas divisões |
| `hide-boxes` | `true`, `false` | `false` | Oculta as molduras (o conteúdo continua) |
| `language` | `auto` ou qualquer idioma do TeX (`german`, `fr`, `portuguese`...) | `auto` | Idioma dos textos impressos |
| pdf-suffix | true, false | true | true: o recolhido e o marcado levam sufixo (documento-collapsed.pdf); false: todos usam documento.pdf |

Exemplo: `\usepackage[output=marked, boxes={section,subsection}, language=es]{expandtex}`.

### Escolher a saída sem editar o arquivo

O valor de `output` pode vir da linha de comando, o que permite gerar os três PDFs do mesmo `.tex`:

```
lualatex "\def\expxoutput{collapsed}\input{documento}"
```

O script `expandtex-build.lua` faz isso por você. **Sempre compile o expandido primeiro**: ele grava `documento.expx` e `documento.expxp`, usados pelos outros para saber os intervalos de páginas.

### As três saídas

- **expanded:** tudo aberto; define a numeração de páginas de referência.
- **collapsed:** cada `exptype` vira um rótulo; todos os `state=open` são fechados (com aviso).
- **marked:** cada trecho segue o seu `state`; as caixas mostram, além do intervalo, os intervalos dos trechos fechados.

A numeração de página impressa nos três PDFs é sempre a do expandido; por isso cabeçalhos, índices e referências apontam para o mesmo lugar nos três.

### Idiomas

`language=auto` segue o `babel` ou o `polyglossia`. Sem eles, usa inglês. `language=` também aceita qualquer nome ou código de idioma do TeX (`german`, `ngerman`, `fr`, `portuguese`, `dutch`...). Os textos prontos existem em **en, es, fr, de, it, pt**. Qualquer outro idioma é aceito, mas usa os textos em inglês e emite um aviso; para traduzi-los, use `\expxtext`, `\expxenvname` e `\expxpagemark` (seção 7). Erros e avisos são sempre em inglês. A interface do HTML segue a mesma regra (`--lang=xx`).

### Outros motores (pdfLaTeX, XeLaTeX)

O pacote funciona em modo de compatibilidade: avisa e gera tudo expandido, sem molduras. Os PDFs recolhido e marcado e o HTML exigem LuaLaTeX.

## 6. Configuração visual das caixas

Configure no preâmbulo com `\expxconfig{chave=valor, ...}` (vale para o documento todo) ou dentro de uma caixa com `\begin{expbox}[chave=valor, ...]` (vale só para ela). **A regra mais específica vence.**

| Chave | Valores | Padrão | Efeito |
| --- | --- | --- | --- |
| `border` | `true`, `false` | `true` | Liga ou desliga a borda |
| `thickness` | comprimento |  | Espessura da linha |
| `color` | expressão xcolor (`blue!60!black`) |  | Cor da moldura |
| `background` | expressão xcolor |  | Cor de fundo |
| `style` | `solid`, `dashed` | `solid` | Linha contínua ou tracejada |
| `page-break` | `open`, `closed` | `open` | Moldura aberta (só laterais) ou fechada em cada folha quando a caixa cruza a página |
| `padding` | comprimento |  | Recuo interno nos quatro lados |
| `padding-left`, `padding-right`, `padding-top`, `padding-bottom` | comprimento |  | Recuo interno por lado |
| `par-indent` | comprimento |  | Recuo da primeira linha dos parágrafos |
| `margin` | comprimento |  | Recuo externo da caixa |
| `width` | comprimento (`0.9\linewidth`) |  | Largura da caixa |
| `align` | `left`, `center`, `right` | `left` | Posição da caixa quando mais estreita que o texto |
| `spacing` | comprimento (mínimo 6pt) |  | Espaço vertical antes e depois |
| `label-align` | `left`, `center`, `right` | `right` | Alinhamento do rótulo da caixa |
| `label-style` | comandos de fonte | `\footnotesize` | Estilo do rótulo da caixa |
| `detail-label-align` | `left`, `center`, `right` | `left` | Alinhamento do rótulo de trecho recolhido |
| `detail-label-style` | comandos de fonte | `\footnotesize\itshape` | Estilo do rótulo de trecho recolhido |
| `hide-in-expanded` | `true`, `false` | `false` | Oculta a moldura só no PDF expandido |

### Exemplos: cada opção isolada

Cada exemplo muda uma única opção. A imagem vem logo abaixo do código.

**Sem borda** (`border=false`):

```latex
\begin{expbox}[border=false]
  Text of the box.
\end{expbox}
```

![Caixa sem borda](img/pt/image27.png)

**Linha mais grossa** (`thickness`):

```latex
\begin{expbox}[thickness=2pt]
  Text of the box.
\end{expbox}
```

![Linha de 2pt](img/pt/image28.png)

**Cor da moldura** (`color`):

```latex
\begin{expbox}[color=red!70!black]
  Text of the box.
\end{expbox}
```

![Moldura vermelha](img/pt/image29.png)

**Cor de fundo** (`background`):

```latex
\begin{expbox}[background=yellow!25]
  Text of the box.
\end{expbox}
```

![Fundo amarelo](img/pt/image30.png)

**Linha tracejada** (`style`):

```latex
\begin{expbox}[style=dashed]
  Text of the box.
\end{expbox}
```

![Moldura tracejada](img/pt/image31.png)

**Recuo interno nos quatro lados** (`padding`):

```latex
\begin{expbox}[padding=12pt]
  Text of the box.
\end{expbox}
```

![Recuo interno de 12pt](img/pt/image32.png)

**Recuo interno diferente em cada lado** (`padding-left`, `padding-right`, `padding-top`, `padding-bottom`):

```latex
\begin{expbox}[padding-left=30pt,
               padding-right=6pt,
               padding-top=14pt,
               padding-bottom=2pt]
  Text of the box.
\end{expbox}
```

![Recuo diferente em cada lado](img/pt/image33.png)

**Sem recuo no início dos parágrafos** (`par-indent`):

```latex
\begin{expbox}[par-indent=0pt]
  First paragraph of the box.

  Second paragraph of the box.
\end{expbox}
```

![Parágrafos sem recuo](img/pt/image34.png)

**Caixa afastada das margens** (`margin`):

```latex
\begin{expbox}[margin=24pt]
  Text of the box.
\end{expbox}
```

![Caixa com margem de 24pt](img/pt/image35.png)

**Caixa mais estreita** (`width`):

```latex
\begin{expbox}[width=0.7\linewidth]
  Text of the box.
\end{expbox}
```

![Caixa com 70% da largura](img/pt/image36.png)

**Caixa estreita e centralizada** (`align=center`):

```latex
\begin{expbox}[width=0.7\linewidth, align=center]
  Text of the box.
\end{expbox}
```

![Caixa centralizada](img/pt/image37.png)

**Caixa estreita à direita** (`align=right`):

```latex
\begin{expbox}[width=0.7\linewidth, align=right]
  Text of the box.
\end{expbox}
```

![Caixa à direita](img/pt/image38.png)

**Mais espaço antes e depois da caixa** (`spacing`). Primeiro, sem a opção:

```latex
Text before the box.

\begin{expbox}
  Text of the box.
\end{expbox}

Text after the box.
```

![Espaço padrão](img/pt/image39.png)

Agora com `spacing=30pt` na caixa:

```latex
Text before the box.

\begin{expbox}[spacing=30pt]
  Text of the box.
\end{expbox}

Text after the box.
```

![Espaço de 30pt](img/pt/image40.png)

**Moldura ao cruzar a página** (`page-break`). Quando o conteúdo de uma caixa não cabe na folha, a caixa continua na folha seguinte. A opção escolhe o que a moldura faz nessa quebra:

| Valor | O que acontece na quebra |
| --- | --- |
| `open` (padrão) | A moldura fica aberta: sem borda inferior na folha que termina e sem borda superior na folha que continua. Só as laterais continuam. |
| `closed` | A moldura fecha no fim da folha e abre de novo no início da próxima: cada folha tem uma caixa completa, com as quatro bordas. |

Vale para todas as caixas (no preâmbulo) ou só para uma:

```latex
% Todas as caixas do documento
\expxconfig{page-break=closed}

% Só esta caixa
\begin{expbox}[page-break=closed]
  ...
\end{expbox}
```

Exemplo com `page-break=open` (o padrão), numa caixa com texto longo. A folha 1 não tem borda inferior e a folha 2 não tem borda superior:

```latex
\begin{expbox}[page-break=open, background=yellow!20]
  \lipsum[1-3]
\end{expbox}
```

![Caixa com moldura aberta ao cruzar a página](img/pt/image41.png)

O mesmo texto com `page-break=closed`. Cada folha mostra a caixa fechada:

```latex
\begin{expbox}[page-break=closed, background=yellow!20]
  \lipsum[1-3]
\end{expbox}
```

![Caixa com moldura fechada ao cruzar a página](img/pt/image42.png)

Se a caixa cabe inteira na folha, as duas opções dão o mesmo resultado. O `page-break` só muda o desenho da moldura: o texto, a numeração das páginas e o conteúdo dos PDFs continuam iguais.

**Esconder a moldura no PDF expandido** (`hide-in-expanded`):

```latex
\begin{expbox}[hide-in-expanded]
  Text of the box.
\end{expbox}
```

![Moldura escondida no PDF expandido](img/pt/image43.png)

Os três exemplos seguintes mudam os rótulos, que aparecem no PDF recolhido. Primeiro, o rótulo padrão:

```latex
\begin{expbox}
  \begin{theorem}Statement.\end{theorem}
  \begin{proof}[{Full proof}, exptype]
    ...
  \end{proof}
\end{expbox}
```

![Rótulos padrão no PDF recolhido](img/pt/image44.png)

**Rótulo da caixa à esquerda e em negrito** (`label-align`, `label-style`), no mesmo documento:

```latex
\begin{expbox}[label-align=left,
               label-style=\small\bfseries]
  ...
\end{expbox}
```

![Rótulo da caixa configurado](img/pt/image45.png)

**Rótulo do trecho recolhido à direita e em negrito** (`detail-label-align`, `detail-label-style`):

```latex
\begin{expbox}[detail-label-align=right,
               detail-label-style=\scriptsize\bfseries]
  ...
\end{expbox}
```

![Rótulo do trecho configurado](img/pt/image46.png)

### Exemplos: várias opções juntas

As opções se combinam livremente, separadas por vírgula. Cada exemplo mostra o resultado logo em seguida.

**Moldura azul, fundo claro, linha mais grossa e recuo interno:**

```latex
\begin{expbox}[color=blue!60!black,
               background=blue!5,
               thickness=1.2pt,
               padding=8pt]
  Text of the box.
\end{expbox}
```

![Combinação: cor, fundo, espessura e recuo](img/pt/image47.png)

**Caixa tracejada, vermelha, mais estreita e centralizada:**

```latex
\begin{expbox}[style=dashed,
               color=red!60!black,
               background=red!3,
               width=0.8\linewidth,
               align=center]
  Text of the box.
\end{expbox}
```

![Combinação: tracejada, vermelha e centralizada](img/pt/image48.png)

**Sem borda, só com fundo cinza e recuo interno:**

```latex
\begin{expbox}[border=false,
               background=gray!15,
               padding=8pt]
  Text of the box.
\end{expbox}
```

![Combinação: sem borda, fundo cinza](img/pt/image49.png)

**Configuração no preâmbulo para todas as caixas, com uma caixa que muda só uma opção:**

```latex
% No preâmbulo (vale para todas as caixas)
\expxconfig{color=blue!60!black,
            background=blue!4,
            padding=5pt}

% Esta caixa usa a configuração do preâmbulo
\begin{expbox}
  Text of the box.
\end{expbox}

% Esta caixa usa a mesma configuração e muda só o estilo da linha
\begin{expbox}[style=dashed]
  Second box: same configuration, but dashed.
\end{expbox}
```

![Duas caixas com a configuração do preâmbulo](img/pt/image50.png)

**Todos os rótulos configurados juntos** (no PDF recolhido):

```latex
\begin{expbox}[label-align=left,
               label-style=\small\bfseries,
               detail-label-align=right,
               detail-label-style=\scriptsize\bfseries]
  ...
\end{expbox}
```

![Todos os rótulos configurados](img/pt/image51.png)

Dicas:

- Quem define `spacing` abaixo de 6pt recebe um aviso e o mínimo é usado.
- Caixas aninhadas contam como níveis de lista do LaTeX (limite de 6 níveis no total).
- `hide-boxes` (opção de pacote) tira as molduras sem mexer no texto, útil para a versão final de impressão.

## 7. Rótulos, textos e referências

Há dois tipos de rótulo:

- **Rótulo da caixa:** impresso no topo e no rodapé da caixa, com o intervalo de páginas expandidas e o número aproximado de páginas recolhidas. Só aparece quando há algo oculto dentro da caixa naquele PDF.
- **Rótulo de trecho:** impresso no lugar de um trecho `exptype` recolhido, com título, intervalo de páginas e contagem aproximada.

A contagem "aprox." é calculada como (página final − página inicial + 1) e é apenas uma estimativa.

### Mudar os textos: `\expxtext{nome}{modelo}`

No modelo, `#1`, `#2` e `#3` são preenchidos pelo pacote:

| Nome | Usado em | `#1` | `#2` | `#3` |
| --- | --- | --- | --- | --- |
| `boxlabel` / `boxlabel1` | Rótulo da caixa (várias páginas / uma página) | intervalo de páginas | páginas recolhidas (aprox.) | não usado |
| `boxlabelm` / `boxlabelm1` | Rótulo da caixa no PDF marcado | intervalo de páginas | páginas recolhidas (aprox.) | intervalos fechados |
| `detlabel` / `detlabel1` | Rótulo de trecho | título | intervalo de páginas | páginas recolhidas (aprox.) |
| `ref` | `\expxref{chave}` | página | número do item |  |
| `backref` | Prefixo da lista "citado em" da bibliografia |  |  |  |
| `pagemark` | Marcador de página no HTML | página |  |  |

Atalhos: `\expxboxlabel`, `\expxmarkedboxlabel`, `\expxreftext`, `\expxpagemark`.

```latex
\expxtext{detlabel}{#1: pp.~#2 (aprox.~#3)}   % título, intervalo, contagem
\expxtext{boxlabel}{Expandido: pp.~#1 — recolhido: ~#2 p.}
\expxpagemark{p.~#1}
```

Se você definir só o plural (`boxlabel`), o singular (`boxlabel1`) usa o mesmo modelo.

### Nome de um trecho sem título

`\expxenvname{proof}{Demonstração}` define o nome mostrado no rótulo quando o trecho recolhido não tem título entre chaves.

**Prioridade do texto do rótulo:** título entre chaves, depois a sua definição no preâmbulo, depois o texto padrão do idioma.

### Referências a páginas do expandido

`\expxref{chave}` é um `\ref` que sabe se o alvo está escondido. Use-o quando o texto aponta para algo que pode estar dentro de uma seção recolhida. O `\label{chave}` deve estar num item numerado (uma equação ou um teorema, por exemplo), não no próprio `proof`, que não tem número.

O que o `\expxref` (ou `\xref`) imprime em cada caso:

- Alvo visível no PDF: o `\ref` normal, ou seja, o número do item.
- Alvo dentro de uma seção escondida (recolhida, ou fechada no PDF marcado): o texto `ref`, que traz o número do item e a página dele no PDF expandido.
- No PDF expandido: sempre o `\ref` normal, porque nada está escondido.

Quando o alvo está escondido, o `\expxref` imprime o texto `ref`, que é um modelo. No idioma português, o modelo padrão tem a forma "\<número> do documento expandido, p. \<página>"; por exemplo, "3 do documento expandido, p. 5".

**Como escrever a referência.** Você escreve o substantivo antes do comando, e o `\expxref` completa o resto. Exemplo:

```latex
Veja a equação~\xref{eq:index}.
```

Resultado:

- Alvo visível, ou PDF expandido: "Veja a equação 3."
- Alvo escondido: "Veja a equação 3 do documento expandido, p. 5."

O substantivo é livre: `teorema~\xref{thm:a}`, `lema~\xref{lem:b}`, `Seção~\xref{sec:c}`.

**Como mudar o texto.** Use `\expxtext{ref}{...}` no preâmbulo. No modelo, `#1` é a página no PDF expandido e `#2` é o número do item. Exemplo:

```latex
\expxtext{ref}{#2 (ver p.~#1 do expandido)}
```

Com esse modelo, o mesmo `equação~\xref{eq:index}` fica assim:

- Alvo visível, ou PDF expandido: "equação 3".
- Alvo escondido: "equação 3 (ver p. 5 do expandido)".

**Atalho.** Para não escrever `\expxref` por extenso, o pacote define um nome curto, que por padrão é `\xref`. Ele é o mesmo comando, só com outro nome.

Você escolhe o nome com a opção `ref-alias`, escrita sem a barra invertida. Exemplos:

```latex
\usepackage[ref-alias=eref]{expandtex}
```

Com essa opção, o atalho passa a ser `\eref{chave}`, e `\xref` deixa de existir.

```latex
\usepackage[ref-alias=none]{expandtex}
```

Com `none`, não há atalho, e só vale `\expxref`.

Se o nome escolhido já estiver definido (por outro pacote ou por você), o ExpandTeX avisa na compilação e não o redefine. Nesse caso, escolha outro nome em `ref-alias` ou use `\expxref`.

### Exemplos: cada texto isolado

Os exemplos usam esta caixa, com um teorema e uma demonstração expansível:

```latex
\begin{expbox}

  \begin{theorem}[Lagrange]
    If $H \le G$ and $G$ is finite, then $|H|$ divides $|G|$.
  \end{theorem}

  \begin{proof}[{Full proof}, exptype]
    The cosets $gH$ partition $G$, and each has $|H|$ elements,
    so $|G|=[G:H]\,|H|$.
  \end{proof}

\end{expbox}
```

**Textos padrão**, sem nenhuma configuração. Os rótulos existem nos PDFs recolhido e marcado:

![Rótulos padrão nos PDFs recolhido e marcado](img/pt/image52.png)

**Rótulo da caixa** (`boxlabel`): `#1` é o intervalo de páginas e `#2` é a contagem aproximada de páginas recolhidas. Vale para o PDF recolhido.

```latex
\expxtext{boxlabel}{Expanded: pages #1 (about #2 collapsed)}
```

![Rótulo da caixa alterado](img/pt/image53.png)

**Rótulo da caixa no PDF marcado** (`boxlabelm`): `#3` são os intervalos fechados.

```latex
\expxtext{boxlabelm}{Marked: pages #1 (about #2 collapsed; closed: #3)}
```

![Rótulo da caixa no PDF marcado](img/pt/image54.png)

**Rótulo do trecho recolhido** (`detlabel`): `#1` é o título, `#2` o intervalo e `#3` a contagem.

```latex
\expxtext{detlabel}{#1 --- expanded pages #2 (about #3 collapsed)}
```

![Rótulo do trecho alterado](img/pt/image55.png)

**Nome de um trecho sem título** (`\expxenvname`). Primeiro, uma demonstração sem título entre chaves e sem a definição. O rótulo usa o nome padrão do idioma:

```latex
\begin{proof}[exptype]
  ...
\end{proof}
```

![Nome padrão do ambiente](img/pt/image56.png)

Agora com o nome definido no preâmbulo:

```latex
\expxenvname{proof}{Demonstration}
```

![Nome do ambiente definido](img/pt/image57.png)

**Prioridade:** se o trecho tem título entre chaves, ele vence a definição de `\expxenvname`. Aqui o título `{Full proof}` continua aparecendo:

```latex
\expxenvname{proof}{Demonstration}

\begin{proof}[{Full proof}, exptype]
  ...
\end{proof}
```

![Título entre chaves vence o nome definido](img/pt/image58.png)

**Referência a um item do expandido** (`\expxref` ou `\xref`): se o alvo está num trecho recolhido, o texto `ref` é impresso, com o número do item dentro dele. Se o alvo está visível, aparece só o número normal de `\ref`.

```latex
\begin{expbox}
  \begin{proof}[{Counting cosets}, exptype]
    The number of cosets of $H$ in $G$ is
    \begin{equation}\label{eq:index}
      [G:H]=\frac{|G|}{|H|}.
    \end{equation}
  \end{proof}
\end{expbox}

See equation~\xref{eq:index}.
```

![xref com o texto padrão](img/pt/image59.png)

Trocando o texto `ref` (`#1` é a página, `#2` é o número do item):

```latex
\expxtext{ref}{#2 (full text, p.~#1)}
```

![xref com texto alterado](img/pt/image60.png)

**Citações e bibliografia.** Com o pacote `backref` (ou `hyperref` com `pagebackref=true`), a lista "citado em" da bibliografia, nos PDFs recolhido e marcado, usa as páginas do PDF expandido. Ela vem precedida do texto `backref`, que no idioma português é "no documento expandido, p. ". Para mudá-lo, use `\expxtext{backref}{...}`. Foi testado só com `backref` e BibTeX; `biblatex` não foi testado.

**Marcador de página no HTML** (`pagemark`): `\expxtext{pagemark}{p.~#1}` muda o texto do marcador de página da saída HTML. Ele não aparece nos PDFs, por isso não há imagem de PDF para este.

### Exemplos: vários textos juntos

Todos os textos configurados ao mesmo tempo, com uma demonstração sem título (nos PDFs recolhido e marcado):

```latex
\expxtext{boxlabel}{Expanded: pages #1 (about #2 collapsed)}
\expxtext{boxlabelm}{Marked: pages #1 (about #2 collapsed; closed: #3)}
\expxtext{detlabel}{#1 --- expanded pages #2 (about #3 collapsed)}
\expxenvname{proof}{Demonstration}
```

![Todos os textos configurados juntos](img/pt/image61.png)

## 8. Gerar os PDFs e o HTML

### Script de build

```
texlua expandtex-build.lua documento                       % os três PDFs + HTML
texlua expandtex-build.lua documento collapsed             % só o recolhido
texlua expandtex-build.lua documento expanded marked       % uma seleção
texlua expandtex-build.lua documento html --folder         % só o HTML, em modo pasta
texlua expandtex-build.lua documento --clean               % remove arquivos auxiliares
```

(Sem a extensão `.tex`.) Em Linux e macOS também há `./build.sh documento`.

| Opção | Efeito |
| --- | --- |
| `expanded`, `collapsed`, `marked`, `html` | Alvos; sem alvo, gera todos |
| `--engine=lualatex` | Motor usado nas compilações |
| `--max-passes=5` | Máximo de passagens por saída |
| `--clean` | Apaga `.aux/.log/.toc/.out/.bbl/.blg/.pdf` (mantém `.expx` e `.expxp`) |
| `--single`, `--folder`, `--cdn`, `--math=`, `--svg=` | Repassadas ao conversor HTML (seção 9) |

O script repete as passagens até `.aux` e `.expx` estabilizarem (como o latexmk), imprime uma linha por saída com passagens, erros e avisos do ExpandTeX, e devolve código de saída diferente de zero se houver erro de LaTeX.

### Saídas e arquivos de dados

| Arquivo | Conteúdo |
| --- | --- |
| `doc.pdf` (expandido), `doc-collapsed.pdf`, `doc-marked.pdf` | Os três PDFs |
| `doc.html` | A versão interativa |
| `doc.expx`, `doc.expxp` | Dados de paginação e estilos gravados pela compilação expandida. Não apague entre as compilações. |

### Compilação manual (sem o script)

1. Compile com `output=expanded` duas vezes.
2. Compile com `output=collapsed` (ou `marked`) duas vezes, usando `\def\expxoutput{collapsed}` na linha de comando ou mudando a opção.
3. Depois de **qualquer** edição no texto, repita a partir do passo 1.

### Margens, papel e fonte

A numeração segue o PDF expandido, então **papel, margens e tamanho da fonte devem ser idênticos nas três compilações**. Defina-os no preâmbulo sem condicioná-los a `\expxoutput`. O pacote grava essas medidas (inclusive `\headheight`, `\headsep`, `\footskip`, o que cobre `geometry` e `fancyhdr`) e avisa "The page layout differs from the expanded PDF" se mudarem. Com `fancyhdr`, `\thepage` mostra a página do expandido em todas as saídas.

## 9. Saída HTML interativa

O `expandtex-build.lua` já gera `documento.html`. Para rodar só o conversor (depois de compilar o expandido, que grava `documento.expx` e `documento.expxp`):

```
texlua expandtex-html.lua documento [--single|--folder|--cdn] [--math=katex|mathjax|svg] [--svg=auto|force|off] [--lang=xx] [--out=arquivo] [--no-markers] [--verbose]
```

### O que você recebe

- **Seções:** cada trecho expansível vira um `<details>`; cada caixa vira uma `<section>` com moldura. O rótulo da caixa (páginas e contagem aproximada) se atualiza ao abrir e fechar trechos.
- **Marcadores de página:** as quebras do PDF expandido ficam sempre visíveis (um traço no ponto da quebra e `p. N` na margem; um sobrescrito em telas estreitas). Dentro de um parágrafo o ponto é encontrado pelas primeiras palavras da página do PDF, normalmente com erro de poucas palavras.
- **Matemática:** KaTeX (embutido em `katex/`). Com `--math=svg`, todas as fórmulas viram SVG feito pelo próprio TeX.
- **Navegação:** referências abrem a seção de destino e um botão "voltar de onde estava" retorna à posição exata; avisos "do documento expandido, p. X" ao lado de referências para seções fechadas; busca (tecla `/`, Enter e Shift+Enter, abre seções com resultado); ir para página; expandir/recolher tudo; sumário.
- **Acessibilidade:** link de salto, marcos de navegação, região ao vivo para leitores de tela, modo escuro, telas estreitas empilham as caixas.

O título de um trecho mostra a dica "(click to collapse/expand)": clicar no título (sumário) de um trecho aberto o fecha, e clicar no texto dentro dele não fecha.

### Modos de saída

| Opção | Resultado |
| --- | --- |
| `--single` (padrão) | Um arquivo autônomo (cerca de 1 MB, com as fontes do KaTeX) |
| `--folder` | Página HTML + pasta `nome-files/` com os recursos |
| `--cdn` | Arquivo pequeno; KaTeX vem de uma CDN (precisa de internet) |

### Fórmulas e figuras

| Opção | Valores | Efeito |
| --- | --- | --- |
| `--math=` | `katex` (padrão), `mathjax` (CDN), `svg` | Como renderizar fórmulas |
| `--svg=` | `auto` (padrão), `force`, `off` | Figuras (TikZ, PDF) como SVG: só quando necessário, sempre ou nunca |

SVG precisa de `latex` + `dvisvgm` ou `pdflatex` + `pdftocairo`; sem eles aparece um marcador e um aviso. Os SVGs ficam em cache na pasta `expandtex-svg-cache`.

### O que o conversor entende

O conversor lê o próprio código-fonte LaTeX e suporta o subconjunto comum: divisões, teoremas, listas, `tabular`, figuras, matemática, notas de rodapé, citações, `\newcommand` e `\lipsum`. Comandos ou ambientes desconhecidos geram um aviso e aparecem como texto simples. Laços escritos em TeX (como `\loop`) não são executados. Se uma macro sua usa laços, contadores ou condicionais (\\loop, \\repeat, \\advance, \\ifnum, \\foreach, \\whiledo, \\setcounter, \\arabic, \\ifx, \\iftrue, \\ifdefined, \\ifthenelse, \\IfBooleanTF, \\csname, \\expandafter e semelhantes), o conversor avisa o nome da macro e deixa de fora o texto dela: o HTML não terá aquele conteúdo, mas os PDFs não são afetados. Escreva essas macros sem laços ou escreva o texto diretamente.

### Abrindo o arquivo

Abra o `.html` em qualquer navegador moderno. No modo `--folder`, mantenha a pasta ao lado da página.

## 10. Limites e problemas comuns

### Limites conhecidos

- Apenas uma coluna.
- A moldura é decoração: não acompanha conteúdo mais largo que a caixa.
- Na última página de uma caixa ainda aberta, as laterais descem até o fim do corpo da página.
- Flutuantes no topo de uma página sobrepõem a moldura.
- Cada caixa consome um nível de lista do LaTeX (limite de 6).
- Em pdfLaTeX/XeLaTeX não há molduras nem PDFs recolhido/marcado.
- O conversor HTML não executa laços escritos em TeX nem macros com contadores e condicionais; nesses casos ele avisa o nome da macro e omite o texto dela. Confira os avisos.

### Problemas comuns

| Sintoma | Causa | Solução |
| --- | --- | --- |
| Rótulos sem intervalos de páginas, ou aviso de dados ausentes | O PDF expandido ainda não foi compilado | Compile o expandido (duas vezes) antes |
| Aviso de dados desatualizados | O texto mudou depois do expandido | Recompile o expandido e depois os outros |
| "The page layout differs from the expanded PDF" | Papel, margens ou fonte diferem entre as compilações | Defina o layout igual, sem depender de `\expxoutput` |
| Erro `exptype` fora de caixa | Ambiente `exptype` sem `expbox` | Envolva em `expbox` ou use `boxes=` |
| Aviso `state=open` fechado | Compilando com `output=collapsed` | Esperado; use `output=marked` para ver os trechos abertos |
| Erro "accepts only a fixed set of choices" | Valor inválido em `language`, `output` ou outra opção | Confira os valores da tabela da seção 5 (\`language\` aceita qualquer idioma, mas um sem tradução emite aviso e usa inglês) |
| HTML sem figura TikZ | Falta `dvisvgm` ou `pdftocairo` | Instale a ferramenta ou use `--svg=off` e aceite o marcador |
| O PDF não mostra molduras | Compilou com pdfLaTeX/XeLaTeX | Use LuaLaTeX |
| Página de erro ao clicar na prévia do HTML | Algumas prévias restringem o navegador | Abra o arquivo `.html` num navegador normal |

### Checklist rápido

1. Copie os arquivos do pacote para a pasta do documento.
2. Use `\usepackage[...]{expandtex}` com LuaLaTeX.
3. Abra uma `expbox` (ou use `boxes=`) e marque os detalhes com `[{Título}, exptype]`.
4. Rode `texlua expandtex-build.lua documento`.
5. Confira os três PDFs e o HTML; ajuste `\expxconfig` e os textos com `\expxtext`.

---

*Créditos: o ExpandTeX é de vcs88, com projeto, código, testes e documentação desenvolvidos em colaboração com o Claude (Anthropic), um assistente de IA. Repositório: https://github.com/vcs88/expandtex*
