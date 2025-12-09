using Random
using Dates
using Printf

#Representa o estado de uma célula
mutable struct Celula
    eh_mina::Bool
    revelada::Bool
    marcada::Bool
    minas_ao_redor::Int
end

#Variáveis do jogo
mutable struct EstadoJogo
    tabuleiro::Matrix{Celula}
    num_linhas::Int
    num_colunas::Int
    num_minas::Int
    num_bandeiras::Int
    jogo_acabou::Bool
    jogo_ganho::Bool
    inicio_jogo::Union{DateTime, Nothing}
    num_movimentos::Int
    mostrar_solucao::Bool
    mina_que_explodiu::Union{Tuple{Int, Int}, Nothing}
end

#Cores pra a interface ficar bonitinha
const COR_RESET                     = "\033[0m"
const COR_NEGRITO                   = "\033[1m"
const COR_CINZA                     = "\033[1;90m"
const COR_VERMELHO                  = "\033[1;31m"
const COR_VERDE                     = "\033[1;32m"
const COR_AMARELO                   = "\033[1;33m"
const COR_AZUL                      = "\033[1;34m"
const COR_MAGENTA                   = "\033[1;35m"
const COR_CIANO                     = "\033[1;36m"
const COR_BRANCO                    = "\033[1;37m"
const COR_BG_AMARELO_TXT_VERMELHO   = "\033[1;31;43m" # fundo amarelo, texto vermelho

#######################################################################################
# CONFIGURAÇÃO DO JOGO

#Ler um inteiro dentro de um intervalo
function ler_inteiro(texto_pergunta::String, minimo::Int, maximo::Int)
    while true
        print(texto_pergunta)
        entrada = strip(readline())
        valor = tryparse(Int, entrada)
        if valor !== nothing && minimo <= valor <= maximo
            return valor
        else
            println("Entrada inválida. Digite um número entre $minimo e $maximo.")
        end
    end
end

#Menu do jogo, usuário escolhe o tamanho do tabuleiro e num de minas
function obter_configuracoes_jogo()
    println("~~~ Bem-vindo ao Campo Minado (Julia) ~~~")
    println("Escolha um nível:")
    println("1: Fácil   (9x9, 10 minas)")
    println("2: Médio   (16x16, 40 minas)")
    println("3: Difícil (16x30, 99 minas)")
    println("4: Customizado")

    while true
        print("Escolha (1-4): ")
        escolha = strip(readline())
        if escolha == "1"
            return 9, 9, 10
        elseif escolha == "2"
            return 16, 16, 40
        elseif escolha == "3"
            return 16, 30, 99
        elseif escolha == "4"
            num_linhas  = ler_inteiro("Linhas: ", 5, 50)   #além de 50, a visualização no terminal fica ruim
            num_colunas = ler_inteiro("Colunas: ", 5, 50)  #mesmo que o de cima
            max_minas   = (num_linhas * num_colunas) - 1
            num_minas   = ler_inteiro("Minas: ", 1, max_minas)
            return num_linhas, num_colunas, num_minas
        else
            println("Entrada inválida. Tente novamente.")
        end
    end
end

#######################################################################################
#INICIALIZAÇÃO DO TABULEIRO

#Lista das coordenadas das células vizinhas
function obter_vizinhos(linha::Int, coluna::Int, num_linhas::Int, num_colunas::Int)
    vizinhos = Tuple{Int, Int}[]
    for desloc_linha in -1:1, desloc_coluna in -1:1
        if desloc_linha == 0 && desloc_coluna == 0
            continue 
        end
        nova_linha  = linha  + desloc_linha
        nova_coluna = coluna + desloc_coluna

        if 1 <= nova_linha <= num_linhas && 1 <= nova_coluna <= num_colunas
            push!(vizinhos, (nova_linha, nova_coluna))
        end
    end
    return vizinhos
end

#Cria o EstadoJogo, planta minas e coloca os números de cada célula
function inicializar_jogo(num_linhas::Int, num_colunas::Int, num_minas::Int)
    
    tabuleiro = Matrix{Celula}(undef, num_linhas, num_colunas)
    for linha in 1:num_linhas, coluna in 1:num_colunas
        tabuleiro[linha, coluna] = Celula(false, false, false, 0)
    end

    #Planta as minas
    todas_coordenadas = [(linha, coluna) for linha in 1:num_linhas for coluna in 1:num_colunas]
    shuffle!(todas_coordenadas)

    coordenadas_minas = todas_coordenadas[1:num_minas]
    for (linha, coluna) in coordenadas_minas
        tabuleiro[linha, coluna].eh_mina = true
    end

    #calcula o num de minas ao redor
    for linha in 1:num_linhas, coluna in 1:num_colunas
        if !tabuleiro[linha, coluna].eh_mina
            contador = 0
            for (linha_viz, coluna_viz) in obter_vizinhos(linha, coluna, num_linhas, num_colunas)
                if tabuleiro[linha_viz, coluna_viz].eh_mina
                    contador += 1
                end
            end
            tabuleiro[linha, coluna].minas_ao_redor = contador
        end
    end

    return EstadoJogo(
        tabuleiro,
        num_linhas,
        num_colunas,
        num_minas,
        0,
        false,
        false,
        nothing,
        0,
        false,
        nothing
    )
end

#######################################################################################
#LÓGICA DE JOGO

#Verifica se as coordenadas são válidas
function coordenada_valida(linha::Union{Int, Nothing},
                           coluna::Union{Int, Nothing},
                           num_linhas::Int,
                           num_colunas::Int)
    return linha !== nothing && coluna !== nothing &&
           1 <= linha <= num_linhas && 1 <= coluna <= num_colunas
end

#coloca/remove bandeira
function alternar_bandeira(estado::EstadoJogo, linha::Int, coluna::Int)
    celula = estado.tabuleiro[linha, coluna]
    if celula.revelada
        println("Não é possível marcar uma célula já revelada.")
        return
    end

    celula.marcada = !celula.marcada
    estado.num_bandeiras += celula.marcada ? 1 : -1
end

#Revela uma célula e, se for vazia, abre da flood fill
function revelar_celula(estado::EstadoJogo, linha::Int, coluna::Int)
    #Inicia o cronômetro
    if estado.inicio_jogo === nothing
        estado.inicio_jogo = Dates.now()
    end

    estado.num_movimentos += 1

    celula = estado.tabuleiro[linha, coluna]

    if celula.revelada
        estado.num_movimentos -= 1 #clicar em uma célula já revelada não conta como movimento
        return
    end

    if celula.marcada
        println("A célula $(linha),$(coluna) está marcada com bandeira. Remova a bandeira primeiro (use 'f $linha $coluna').")
        estado.num_movimentos -= 1
        return
    end

    if celula.eh_mina
        estado.jogo_acabou = true
        estado.jogo_ganho = false
        estado.mina_que_explodiu = (linha, coluna)
        return
    end

    #Flood-fill usando uma pilha explícita para evitar recursão profunda
    pilha_revelacao = [(linha, coluna)]

    while !isempty(pilha_revelacao)
        (linha_atual, coluna_atual) = pop!(pilha_revelacao)
        celula_atual = estado.tabuleiro[linha_atual, coluna_atual]

        #Ignora se já estiver revelada ou marcada
        if celula_atual.revelada || celula_atual.marcada
            continue
        end

        celula_atual.revelada = true

        #se for uma casa "vazia" (sem minas ao redor), adiciona vizinhos na pilha
        if celula_atual.minas_ao_redor == 0
            for (linha_viz, coluna_viz) in obter_vizinhos(linha_atual, coluna_atual,
                                                          estado.num_linhas, estado.num_colunas)
                celula_vizinha = estado.tabuleiro[linha_viz, coluna_viz]
                if !celula_vizinha.revelada
                    push!(pilha_revelacao, (linha_viz, coluna_viz))
                end
            end
        end
    end
end

#Retorna vitoria se todas as celulas sem mina foram reveladas
function verificar_vitoria(estado::EstadoJogo)
    for linha in 1:estado.num_linhas, coluna in 1:estado.num_colunas
        celula = estado.tabuleiro[linha, coluna]
        if !celula.eh_mina && !celula.revelada
            return false
        end
    end
    return true
end

#Interpretação e executação de comandos do usuário
function processar_comando(estado::EstadoJogo, linha::String)
    partes = split(lowercase(strip(linha)))
    if isempty(partes)
        return
    end
    comando = partes[1]

    if comando == "q" || comando == "quit"
        estado.jogo_acabou = true

    elseif comando == "h" || comando == "help"
        imprimir_ajuda()

    elseif comando == "s" || comando == "show"
        estado.mostrar_solucao = !estado.mostrar_solucao
        println("Modo solução: $(estado.mostrar_solucao ? "ON" : "OFF")")

    elseif comando == "f" || comando == "flag"
        if length(partes) == 3
            linha_cel  = tryparse(Int, partes[2])
            coluna_cel = tryparse(Int, partes[3])
            if coordenada_valida(linha_cel, coluna_cel, estado.num_linhas, estado.num_colunas)
                alternar_bandeira(estado, linha_cel, coluna_cel)
            else
                println("Coordenadas inválidas. Use índices a partir de 1: f <linha> <coluna>")
            end
        else
            println("Uso: f <linha> <coluna>")
        end

    elseif comando == "r" || comando == "reveal"
        if length(partes) == 3
            linha_cel  = tryparse(Int, partes[2])
            coluna_cel = tryparse(Int, partes[3])
            if coordenada_valida(linha_cel, coluna_cel, estado.num_linhas, estado.num_colunas)
                revelar_celula(estado, linha_cel, coluna_cel)
            else
                println("Coordenadas inválidas. Use índices a partir de 1: r <linha> <coluna>")
            end
        else
            println("Uso: r <linha> <coluna>")
        end

    else
        println("Comando desconhecido: '$comando'. Digite 'h' para ajuda.")
    end
end

#######################################################################################
#INTERFACE DE TEXTO

#Retorna o numero com a cor correspondente
function caractere_numero(n::Int)
    if n == 0
        return " "  # 0 vira espaço em branco
    elseif n == 1
        return "$(COR_AZUL)1$(COR_RESET)"
    elseif n == 2
        return "$(COR_VERDE)2$(COR_RESET)"
    elseif n == 3
        return "$(COR_VERMELHO)3$(COR_RESET)"
    elseif n == 4
        return "$(COR_MAGENTA)4$(COR_RESET)"
    elseif n == 5
        return "$(COR_AMARELO)5$(COR_RESET)"
    elseif n == 6
        return "$(COR_CIANO)6$(COR_RESET)"
    elseif n == 7
        return "$(COR_BRANCO)7$(COR_RESET)"
    elseif n == 8
        return "$(COR_CINZA)8$(COR_RESET)"
    else
        return "?"  #fudeu fudeu fudeu (deu algo de não devia)
    end
end

#Formata o tempo decorrido como minutos e segundos (mm:ss)
function formatar_tempo(estado::EstadoJogo)
    if estado.inicio_jogo === nothing
        return "00:00"
    end

    duracao = Dates.now() - estado.inicio_jogo   #Millisecond
    total_milisegundos = Dates.value(duracao)
    total_segundos = total_milisegundos ÷ 1000

    minutos = total_segundos ÷ 60
    segundos = total_segundos % 60

    return @sprintf("%02d:%02d", minutos, segundos)
end

#Decide qual caractere mostrar para a célula
function caractere_celula(celula::Celula, linha::Int, coluna::Int, estado::EstadoJogo)
    explodida = (linha, coluna) == estado.mina_que_explodiu

    #Exibicão final (derrota)
    if estado.mostrar_solucao || (estado.jogo_acabou && !estado.jogo_ganho)
        if explodida
            return "$(COR_BG_AMARELO_TXT_VERMELHO)X$(COR_RESET)"     #mina explodiu
        elseif celula.eh_mina && !celula.marcada
            return "$(COR_VERMELHO)*$(COR_RESET)"                    #mina não marcada
        elseif celula.eh_mina && celula.marcada
            return "$(COR_VERDE)F$(COR_RESET)"                       #mina marcada certo
        elseif !celula.eh_mina && celula.marcada
            return "$(COR_AMARELO)W$(COR_RESET)"                     #bandeira errada
        else
            return caractere_numero(celula.minas_ao_redor)           #célula normal
        end
    end

    #Exibicão durante o jogo
    if celula.marcada
        return "$(COR_AMARELO)F$(COR_RESET)"                         #bandeira
    elseif !celula.revelada
        return "$(COR_CINZA).$(COR_RESET)"                           #célula coberta
    else
        return caractere_numero(celula.minas_ao_redor)               #célula revelada
    end
end

function limpar_tela()
    print("\033[2J\033[H")
end

#Imprime o tabuleiro com as estatísticas do jogo
function imprimir_tabuleiro(estado::EstadoJogo)
    limpar_tela()
    println("--- $(COR_NEGRITO)Campo Minado (Julia Edition)$(COR_RESET) ---")

    minas_restantes = estado.num_minas - estado.num_bandeiras
    tempo_str = formatar_tempo(estado)

    println("Minas: $(COR_AMARELO)$(minas_restantes)$(COR_RESET)  |  Movimentos: $(COR_CIANO)$(estado.num_movimentos)$(COR_RESET)  |  Tempo: $(COR_CIANO)$(tempo_str)$(COR_RESET)")
    println("-------------------------------------")

    #Cabeçalho das colunas
    print("    ")
    for coluna in 1:estado.num_colunas
        Printf.@printf " %2d" coluna
    end
    println()
    print("   --")
    for _ in 1:estado.num_colunas
        print("---")
    end
    println()

    #Cabeçalho das linhas
    for linha in 1:estado.num_linhas
        Printf.@printf "%2d |" linha
        for coluna in 1:estado.num_colunas
            caractere = caractere_celula(estado.tabuleiro[linha, coluna], linha, coluna, estado)
            Printf.@printf " %s " caractere
        end
        println()
    end

    println("-------------------------------------")
    println("Comandos: 'r <linha> <coluna>', 'f <linha> <coluna>', 'h' (ajuda), 'q' (sair)")
end

#Mensagem de help
function imprimir_ajuda()
    println("\n--- Ajuda do Campo Minado ---")
    println("Os comandos usam índices baseados em inteiros (linha, coluna).")
    println("Ao clicar em uma célua, um número aparece. Esse número indica quantas minas existem nas 8 casas vizinhas (tocando lados e diagonais).")
    println("Exemplo: se você vê o número 1, isso significa que existe somente uma mina ou redor. Se ele toca apenas um quadrado não revelado, aquele quadrado devinitivamente é a mina.")
    println("Comandos disponíveis:")
    println("  r <l> <c>   (ou revelar) - Revela a célula em (linha l, coluna c)")
    println("  f <l> <c>   (ou flag)   - Coloca/Remove bandeira em (l, c)")
    println("  h           (ou help)   - Mostra essa tela")
    println("  q           (ou quit)   - Sai do jogo")
    print("\nPressione Enter para continuar.")
    readline()
end

#######################################################################################
# LOOP PRINCIPAL DO JOGO

function loop_jogo(estado::EstadoJogo)
    while !estado.jogo_acabou
        imprimir_tabuleiro(estado)  #mostra o estado atual

        #Checa vitória
        if verificar_vitoria(estado)
            estado.jogo_acabou = true
            estado.jogo_ganho = true
            break
        end

        print("\n> ")
        linha_comando = ""
        try
            linha_comando = readline()
        catch erro
            # Trata Ctrl+C / Ctrl+D
            if erro isa EOFError || erro isa InterruptException
                println("\nSaindo...")
                estado.jogo_acabou = true
                break
            else
                rethrow(erro)
            end
        end

        processar_comando(estado, linha_comando)
    end

    #Mensagem de fim de jogo
    println("\n--- Fim de Jogo ---")
    if estado.jogo_ganho
        println("$(COR_VERDE) VOCÊ VENCEU! $(COR_RESET)")
    elseif estado.mina_que_explodiu !== nothing
        println("$(COR_VERMELHO) BOOM! Você selecionou uma mina.$(COR_RESET)")
    else
        println("Jogo encerrado.")
    end

    #Mostra o tabuleiro revelado se perdeu
    if !estado.jogo_ganho
        estado.mostrar_solucao = true
    end

    imprimir_tabuleiro(estado) 
    println("Tempo final: $(formatar_tempo(estado))  |  Movimentos: $(estado.num_movimentos)")
end

#######################################################################################
#FUNÇÃO PRINCIPAL

#Ponto de entrada do jogo
function main()
    try
        num_linhas, num_colunas, num_minas = obter_configuracoes_jogo()
        estado = inicializar_jogo(num_linhas, num_colunas, num_minas)
        loop_jogo(estado)

    catch erro
        if erro isa InterruptException
            println("\nJogo interrompido. Saindo.")
        else
            println("\nOcorreu um erro inesperado:")
            rethrow(erro)
        end
    end
end

#######################################################################################
# PONTO DE ENTRADA DO SCRIPT

main()