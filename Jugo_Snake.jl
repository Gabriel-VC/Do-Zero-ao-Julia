using Gtk4, Graphics, Random

const WIN_L = 800
const WIN_A = 800

const CELL_SIZE = 20.0
const GRID_COLS = Int(floor(WIN_L / CELL_SIZE))
const GRID_LINS = Int(floor(WIN_A / CELL_SIZE))

#frequência de atualizacao
const TIMER_MS = 30

#ticks de espera para movimento AUMENTE para deixar MAIS LENTO
const TICKS_MOVE = 5
tick_counter = 0

#Estado do jogo
snake = [
    (Int(GRID_COLS ÷ 2), Int(GRID_LINS ÷ 2)),
    (Int(GRID_COLS ÷ 2) - 1, Int(GRID_LINS ÷ 2)),
    (Int(GRID_COLS ÷ 2) - 2, Int(GRID_LINS ÷ 2)),
]

#direcao
direcao = (1, 0) #direcao atual
direcao_pendente = direcao #direcao pendente

#posição da comida
food = (0, 0)

game_over = false
score = 0

game_running = false #controle se o jogo está rodando ou esperando o ESPAÇO

#Funções auxiliares

#Converte coordenadas de célula
@inline function cell_to_pixel(col, lin)
    x = (col - 1) * CELL_SIZE
    y = (lin - 1) * CELL_SIZE
    return x, y
end

#Gera uma nova comida
function place_food!()
    global food
    while true
        fx = rand(1:GRID_COLS)
        fy = rand(1:GRID_LINS)
        
        if !((fx, fy) in snake)
            food = (fx, fy)
            return
        end
    end
end

#Reseta o jogo
function reset_game!()
    global snake, direcao, direcao_pendente, food,
           game_over, score, game_running, tick_counter

    snake = [
        (Int(GRID_COLS ÷ 2), Int(GRID_LINS ÷ 2)),
        (Int(GRID_COLS ÷ 2) - 1, Int(GRID_LINS ÷ 2)),
        (Int(GRID_COLS ÷ 2) - 2, Int(GRID_LINS ÷ 2)),
    ]
    direcao = (1, 0)
    direcao_pendente = direcao
    score = 0
    game_over = false
    game_running = false # volta parado, precisa de espaço
    tick_counter = 0
    place_food!()
end


#Janela
canvas = GtkCanvas()
win = GtkWindow(canvas, "Snake com Gtk4", WIN_L, WIN_A)
Gtk4.resizable(win, false)

place_food!() # coloca a primeira comida


@guarded draw(canvas) do widget
    ctx = getgc(canvas)
    larg = width(canvas)
    altu = height(canvas)

    # fundo
    set_source_rgb(ctx, 0, 0, 0)
    rectangle(ctx, 0, 0, larg, altu)
    fill(ctx)

    #grade visual
    set_source_rgb(ctx, 0.1, 0.1, 0.1)
    for c in 0:GRID_COLS
        x = c * CELL_SIZE
        move_to(ctx, x, 0)
        line_to(ctx, x, altu)
    end
    for r in 0:GRID_LINS
        y = r * CELL_SIZE
        move_to(ctx, 0, y)
        line_to(ctx, larg, y)
    end
    stroke(ctx)

    #desenha a comida (quadrado vermelho)
    set_source_rgb(ctx, 1, 0, 0)
    fx, fy = food
    px, py = cell_to_pixel(fx, fy)
    rectangle(ctx, px + 2, py + 2, CELL_SIZE - 4, CELL_SIZE - 4)
    fill(ctx)

    #desenha a snake
    for (idx, (cx, cy)) in enumerate(snake)
        sx, sy = cell_to_pixel(cx, cy)
        if idx == 1
            set_source_rgb(ctx, 0.2, 1.0, 0.2) #cabeça
        else
            set_source_rgb(ctx, 0.0, 0.6, 0.0) #corpo
        end
        rectangle(ctx, sx + 1, sy + 1, CELL_SIZE - 2, CELL_SIZE - 2)
        fill(ctx)
    end

    #game over
    if game_over
        set_source_rgba(ctx, 0, 0, 0, 0.5)
        rectangle(ctx, 0, 0, larg, altu)
        fill(ctx)
    elseif !game_running
        set_source_rgba(ctx, 0, 0, 0, 0.4)
        rectangle(ctx, 0, 0, larg, altu)
        fill(ctx)

    end
end

#Lógica de atualização (timer)

function update_game()
    global snake, direcao, direcao_pendente, food,
           game_over, score, game_running, tick_counter

    if !game_running
        draw(canvas)
        return true
    end

    if game_over
        draw(canvas)
        return true
    end

    #contador de ticks para controlar a velocidade
    tick_counter += 1
    if tick_counter < TICKS_MOVE
        draw(canvas)
        return true
    end

    tick_counter = 0

    #aplica a direção escolhida
    direcao = direcao_pendente
    dx, dy = direcao

    head = snake[1]
    nova_head = (head[1] + dx, head[2] + dy)

    #colisao com paredes
    if nova_head[1] < 1 || nova_head[1] > GRID_COLS ||
       nova_head[2] < 1 || nova_head[2] > GRID_LINS
        game_over = true
        game_running = false
        println("Game Over! Pontuação: $score")
        draw(canvas)
        return true
    end

    #colisao com corpo
    if nova_head in snake
        game_over = true
        game_running = false
        println("Game Over! Pontuação: $score")
        draw(canvas)
        return true
    end

    pushfirst!(snake, nova_head)

    #se comeu a comida
    if nova_head == food
        score += 1
        place_food!()
    else
        pop!(snake)
    end

    # redesenha
    draw(canvas)
    return true 
end

Gtk4.g_timeout_add(update_game, TIMER_MS) #chama update_game frequentemente

#Controles de teclado

eck = GtkEventControllerKey(win)

signal_connect(eck, "key-pressed") do controller, keyval, keycode, state
    global direcao_pendente, game_running

    c = Char(keyval)

    novadir = nothing
    if c == 'w' || c == 'W'
        novadir = (0, -1)
    elseif c == 's' || c == 'S'
        novadir = (0, 1)
    elseif c == 'a' || c == 'A'
        novadir = (-1, 0)
    elseif c == 'd' || c == 'D'
        novadir = (1, 0)
    elseif c == 'r' || c == 'R' # tecla reset
        
        reset_game!()
        draw(canvas)
        return nothing
    elseif c == ' ' # ESPAÇO
        if game_over
            reset_game!()
        end
        game_running = true  
        draw(canvas)
        return nothing
    end

    if novadir !== nothing
        # impede 180°
        global direcao
        dx, dy = direcao
        ndx, ndy = novadir
        if (ndx, ndy) != (-dx, -dy)
            direcao_pendente = novadir
        end
    end

    nothing
end

show(win)

if !isinteractive()
    Gtk4.GLib.start_main_loop()
end