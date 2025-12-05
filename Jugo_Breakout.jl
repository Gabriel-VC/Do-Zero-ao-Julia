using Gtk4, Graphics

#janela
const WIN_L = 800   #largura
const WIN_A = 600   #altura

#paddle
const PADDLE_L = 80.0
const PADDLE_A = 15.0
const PADDLE_DIST_BORDA = 30.0 #dist da borda inferior

paddle_x = (WIN_L - PADDLE_L)/2 #posição inicial do paddle

#"bola"
const BALL_SIZE = 12.0
ball_vx = 3.0 #velocidade horizontal
ball_vy = 3.0 #velocidade vertical

ball_x  = paddle_x + PADDLE_L/2 - BALL_SIZE/2 #posição inicial "bola"
ball_y  = WIN_A - PADDLE_DIST_BORDA - BALL_SIZE - 50.0 #posição inicial "bola"

#Tijolos
const TIJOLO_LINS = 5
const TIJOLO_COLS = 10
const TIJOLO_A    = 20.0
const TIJOLO_TOP  = 50.0 #altura onde começam os tijolos
const TIJOLO_GAP  = 4.0  #espaçamento entre tijolos

#matriz de "vivo" / "morto" para o tijolo
TIJOLOs = fill(true, TIJOLO_LINS, TIJOLO_COLS)

const ACELERACAO = 1.05
restart_count = 0 #pra ver quantas vezes você perdeu a "bola"

#colisao entre retangulos
function rect_intersects(ax, ay, aw, ah, bx, by, bw, bh)
    ax < bx + bw && ax + aw > bx &&
    ay < by + bh && ay + ah > by
end

#resetar a bola acima do paddle
function reset_ball!()
    global ball_x, ball_y, ball_vx, ball_vy
    ball_x = paddle_x + PADDLE_L/2 - BALL_SIZE/2
    ball_y = WIN_A - PADDLE_DIST_BORDA - BALL_SIZE - 50.0
    ball_vx = 3.0
    ball_vy = -3.0
end



canvas = GtkCanvas()
win = GtkWindow(canvas, "Block Buster com Gtk4", WIN_L, WIN_A)
Gtk4.resizable(win, false)   # tamanho fixo

# Desenho do canvas
@guarded draw(canvas) do widget
    ctx = getgc(canvas)
    larg = width(canvas)
    altu = height(canvas)

    #fundo branco
    set_source_rgb(ctx, 1, 1, 1)
    rectangle(ctx, 0, 0, larg, altu)
    fill(ctx)

    #Tijolos
    TIJOLO_w = larg / TIJOLO_COLS
    for i in 1:TIJOLO_LINS
        for j in 1:TIJOLO_COLS
            if TIJOLOs[i, j]
                bx = (j-1) * TIJOLO_w + TIJOLO_GAP/2
                by = TIJOLO_TOP + (i-1) * TIJOLO_A + TIJOLO_GAP/2

                set_source_rgb(ctx, 0.2, 0.6, 0.9) 
                rectangle(ctx, bx, by, TIJOLO_w - TIJOLO_GAP, TIJOLO_A - TIJOLO_GAP)
                fill(ctx)
            end
        end
    end

    #"bola"
    set_source_rgb(ctx, 1, 0, 0) #vermelho
    rectangle(ctx, ball_x, ball_y, BALL_SIZE, BALL_SIZE)
    fill(ctx)

    #"paddle"
    paddle_y = altu - PADDLE_DIST_BORDA
    set_source_rgb(ctx, 0, 0, 1) #azul
    rectangle(ctx, paddle_x, paddle_y, PADDLE_L, PADDLE_A)
    fill(ctx)
end

#core
function update_game()
    global ball_x, ball_y, ball_vx, ball_vy, TIJOLOs, restart_count

    larg = width(canvas)
    altu = height(canvas)

    ball_x += ball_vx
    ball_y += ball_vy

    #colisao com paredes esquerda/direita
    if ball_x < 0
        ball_x = 0
        ball_vx = -ball_vx
    elseif ball_x + BALL_SIZE > larg
        ball_x = larg - BALL_SIZE
        ball_vx = -ball_vx
    end

    #colisao com topo
    if ball_y < 0
        ball_y = 0
        ball_vy = -ball_vy
    end

    # colisão com paddle
    paddle_y = altu - PADDLE_DIST_BORDA
    if rect_intersects(ball_x, ball_y, BALL_SIZE, BALL_SIZE, paddle_x, paddle_y, PADDLE_L, PADDLE_A) &&
       ball_vy > 0 
        ball_y = paddle_y - BALL_SIZE - 1
        ball_vy = -abs(ball_vy)

        #varia o angulo conforme posição do impacto
        hit_center    = ball_x + BALL_SIZE/2
        paddle_center = paddle_x + PADDLE_L/2
        offset = (hit_center - paddle_center) / (PADDLE_L/2)  # ~[-1, 1]
        ball_vx = 4.0 * offset
    end

    #colisao com tijolos
    TIJOLO_w = larg / TIJOLO_COLS
    hit = false
    for i in 1:TIJOLO_LINS
        for j in 1:TIJOLO_COLS
            if TIJOLOs[i, j]
                bx = (j-1) * TIJOLO_w + TIJOLO_GAP/2
                by = TIJOLO_TOP + (i-1) * TIJOLO_A + TIJOLO_GAP/2
                bw = TIJOLO_w - TIJOLO_GAP
                bh = TIJOLO_A - TIJOLO_GAP

                if rect_intersects(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                                   bx, by, bw, bh)
                    TIJOLOs[i, j] = false # destrói o tijolo
                    ball_vy = -ball_vy # rebate verticalmente

                    ball_vx *= ACELERACAO
                    ball_vy *= ACELERACAO

                    hit = true
                    break
                end
            end
        end
        hit && break
    end

    #reiniciar
    if ball_y > altu
        restart_count += 1
        println("Reinícios da bola: $restart_count")
        reset_ball!()
    end

    draw(canvas)
    return true 
end

Gtk4.g_timeout_add(update_game, 16) # chama update_game ~60 fps

#Teclado
eck = GtkEventControllerKey(win)

signal_connect(eck, "key-pressed") do controller, keyval, keycode, state
    global paddle_x

    c = Char(keyval)
    step = 20.0  # quantos pixels o paddle anda

    larg = width(canvas)

    if c == 'd' || c == 'D'
        paddle_x += step
    elseif c == 'a' || c == 'A'
        paddle_x -= step
    end

    paddle_x = clamp(paddle_x, 0, larg - PADDLE_L) #limita paddle dentro da tela

    draw(canvas)
    nothing
end

show(win)

if !isinteractive()
    Gtk4.GLib.start_main_loop()
end