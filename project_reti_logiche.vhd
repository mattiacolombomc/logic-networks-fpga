-- *****************************************************************************************************
-- *                       Mattia Colombo, PoliMi, Giugno 2024                                         *
-- *****************************************************************************************************
-- ***************************************************
-- *                       FSM                       *
-- ***************************************************
library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.NUMERIC_STD.ALL;


entity project_reti_logiche is
    Port ( i_clk : in std_logic;
           i_rst : in std_logic;
           i_start : in std_logic;
           i_add : in std_logic_vector(15 downto 0);
           i_k : in std_logic_vector(9 downto 0);
           
           o_done : out std_logic;
           
           o_mem_addr : out std_logic_vector(15 downto 0);
           i_mem_data : in std_logic_vector (7 downto 0);
           o_mem_data : out std_logic_vector (7 downto 0);
           o_mem_we : out std_logic;
           o_mem_en : out std_logic
    );
end project_reti_logiche;

architecture fsm_arch of project_reti_logiche is
component datapath is
    Port (
        i_clk : in std_logic;
        i_rst : in std_logic;
        i_start : in std_logic; 
        --dati dalla e per memoria
        i_add : in std_logic_vector(15 downto 0);
        i_mem_data : in std_logic_vector (7 downto 0);
        o_mem_data : out std_logic_vector (7 downto 0);
        o_mem_addr : out std_logic_vector(15 downto 0);
        i_k : in std_logic_vector(9 downto 0); 
        --segnali interni al datapath per inizializzazione registri, sfruttati da FSM
        --cn_incr e' segnale proveniente da FSM che indica al datapath di incrementare il counter, utilizzato sia per tenere traccia del numero di coppie lette, sia - dopo averlo moltiplicato per 2 - per calcolare lo spiazzamento dal base address per l'indirizzo di memoria
        cn_incr : in std_logic;
        --lastWnotZeroSave per caricare w_out SOLO quando voglio, per evitare che nel posto dove devono essere salvate solo le word vengano salvati anche i credibility byte scritti in memoria nel CC precedente
        lastWnotZeroSave : in std_logic;
        r2_load : in std_logic; --serve ad avere la facolta' di interrompere il caricamento di R2, e quindi c_out, quando non serve (es. quando sto scrivendo in memoria il credibility byte)
        --c_decrement e' segnale proveniente da FSM che indica al datapath di decrementare il counter, evitando doppi decrementi in un ciclo di calcolo
        c_decrement : in std_logic;
        --segnali di controllo dei mux
        cred_w : in std_logic;
        --uscita del comparatore di uguaglianza
        o_end : out std_logic
    );
end component;

signal o_end : std_logic;
signal cn_incr : std_logic;
signal cred_w : std_logic;
signal lastWnotZeroSave : std_logic;
signal c_decrement : std_logic;
signal r2_load : std_logic;
type S is (S0, toReadW, Swait, decide, StoreWnotZero, SwriteW, waitforC, SwriteC, SpostWriteC, stopState);
signal cur_state, next_state : S;
begin
    DATAPATH0: datapath port map(
        i_clk => i_clk,
        i_rst => i_rst,
        i_start => i_start,
        i_add => i_add,
        i_mem_data => i_mem_data,
        o_mem_data => o_mem_data,
        o_mem_addr => o_mem_addr,
        i_k => i_k,
        cn_incr => cn_incr,
        cred_w => cred_w,
        o_end => o_end,
        lastWnotZeroSave => lastWnotZeroSave,
        c_decrement => c_decrement,
        r2_load => r2_load
    );

    process(i_clk, i_rst)
    begin
        if(i_rst = '1') then
            cur_state <= S0;
        elsif i_clk'event and i_clk = '1' then
            cur_state <= next_state;
        end if;
    end process;

-- ***************************************************
-- *       FSM - FUNZIONE STATO PROSSIMO             *
-- ***************************************************
    process(cur_state, i_start, o_end)
    begin
        next_state <= cur_state;
        case cur_state is
            when S0 =>
                if i_start = '1' then
                    next_state <= toReadW;
                end if;
            when toReadW =>
                if o_end = '1' then
                    next_state <= stopState;
                else
                    next_state <= Swait;
                end if;
            when Swait =>
                next_state <= decide;
            when decide =>
                if i_mem_data = "00000000" then
                    next_state <= SwriteW; --se la parola e' zero, sovrascrivere con l'ultima WnotZero
                else
                    next_state <= StoreWnotZero; --altrimenti salvare la WnotZero in memoria
                end if;
            when StoreWnotZero =>
                next_state <= SwriteC;
            when SwriteW =>
                next_state <= waitforC;
            when waitforC =>
                next_state <= SwriteC;
            when SwriteC =>
                next_state <= SpostWriteC;
            when SpostWriteC =>
                next_state <= toReadW;
            when stopState =>
            if i_start = '0' then
                next_state <= S0; -- Transizione a S0 quando i_start e' '0'
            end if;
        end case;
    end process;

-- ***************************************************
-- *            FSM - FUNZIONE D'USCITA              *
-- ***************************************************
    process(cur_state)
    begin
        --Assegno valori di default a tutte le possibili uscite dell'FSM
        o_mem_en <= '0';
        o_mem_we <= '0';
        cn_incr <= '0';
        cred_w <= '0';
        o_done <= '0';
        lastWnotZeroSave <= '0';
        c_decrement <= '0';
        r2_load <= '1';
        case cur_state is
            when S0 =>
                o_done <= '0';
            when toReadW =>
                o_mem_en <= '1';
                o_mem_we <= '0';
                cn_incr <= '0';
                cred_w <= '0';
                lastWnotZeroSave <= '0';
            when Swait =>
            when decide =>
                o_mem_en <= '1';
                lastWnotZeroSave <= '0'; --evita che lastWnotZero venga sovrascritto dalla precedente scrittura di byte di credibilita'
                c_decrement <= '0'; --C e' gia' stato decrementato, non c'e' bisogno di farlo di nuovo
            when StoreWnotZero =>
                o_mem_en <= '1';
                lastWnotZeroSave <= '1'; --salva la W, ora che e' corretta
                c_decrement <= '1'; --ora C puo' decrementarsi di nuovo
            when SwriteW =>
                o_mem_en <= '1';
                o_mem_we <= '1';
                cred_w <= '0';
                lastWnotZeroSave <= '0';
                c_decrement <= '1'; --ora C puo' decrementarsi di nuovo
            when SpostWriteC =>
                o_mem_en <= '0';
                o_mem_we <= '0';
            when waitforC =>
                cred_w <= '1';
                r2_load <= '0';
            when SwriteC =>
                r2_load <= '0';
                cred_w <= '1';
                o_mem_en <= '1';
                o_mem_we <= '1';
                cn_incr <= '1';
            when stopState =>
                o_done <= '1'; -- per mantenere o_done a '1' fino a quando i_start non diventa '0'
        end case;
    end process;
end architecture;



-- ***************************************************
-- *                    DATAPATH                     *
-- ***************************************************
library IEEE;
use IEEE.std_logic_1164.ALL;
use IEEE.std_logic_UNSIGNED.ALL;
use IEEE.numeric_std.ALL;  -- Per utilizzare funzioni di conversione numerica
entity datapath is 
Port (
        i_clk : in std_logic;
        i_rst : in std_logic;
        i_start : in std_logic; -- Aggiungi il segnale di start
        i_add : in std_logic_vector(15 downto 0);
        i_mem_data : in std_logic_vector (7 downto 0);
        o_mem_data : out std_logic_vector (7 downto 0);
        o_mem_addr : out std_logic_vector(15 downto 0);
        i_k : in std_logic_vector(9 downto 0); -- 10 BIT!!!!
        cn_incr : in std_logic;
        lastWnotZeroSave : in std_logic;
        r2_load : in std_logic;
        c_decrement : in std_logic;
        cred_w : in std_logic;
        o_end : out std_logic
    );
end datapath;

architecture datapath_arch of datapath is
        signal w_out : std_logic_vector (7 downto 0); 
        signal c_out : std_logic_vector (7 downto 0);
        signal cn_out : std_logic_vector (15 downto 0); --il padding deve poter contenere 15 bit, come l'address
        signal decremented_c_out : std_logic_vector (7 downto 0);
        signal sum : std_logic_vector(15 downto 0); --la somma di indirizzo e spiazzamento puo' essere al massimo 16 bit, da specifica il BUS indirizzi della RAM e' a 16 bit
        signal m1 : std_logic_vector(7 downto 0);
        signal m2 : std_logic_vector(7 downto 0);
        signal i_mem_data_not_zero : std_logic; --risultato confronto M1 != 0
        signal m3 : std_logic_vector(15 downto 0); --m3 deve poter contenere cn_out, quindi 15 bit
    
    begin
-- ***************************************************
-- *                     R1                           *
-- ***************************************************
        process(i_clk, i_rst)
        begin
            if (i_rst = '1') then
                w_out <= (others => '0'); 
            elsif i_clk'event and i_clk = '1' then
                if i_start = '1' then
                    if (i_mem_data /= "00000000") and (lastWnotZeroSave = '1') then
                        w_out <= i_mem_data;
                    end if;
                elsif i_start = '0' then
                    w_out <= (others => '0'); 
                end if;
            end if;
        end process;
    
-- ***************************************************
-- *                     M1                           *
-- ***************************************************
        with cred_w select
            m1 <= w_out when '0',
                  c_out when '1',
                  (others => 'X') when others;
        o_mem_data <= m1;
    
        i_mem_data_not_zero <= '1' when i_mem_data /= "00000000" else '0';
    
-- ***************************************************
-- *                     M2                           *
-- ***************************************************
        process(i_clk, i_rst)
        begin
            if (i_rst = '1') then
                decremented_c_out <= (others => '0'); 
            elsif i_clk'event and i_clk = '1' then
                if i_start = '1' then
                    if to_integer(unsigned(c_out)) - 1 < 0 then
                        decremented_c_out <= (others => '0');
                    elsif c_decrement = '1' then
                        decremented_c_out <= std_logic_vector(unsigned(c_out) - 1);
                    end if;
                elsif i_start = '0' then
                    decremented_c_out <= (others => '0');
                end if;
            end if;
        end process;
    
        with i_mem_data_not_zero select
            m2 <= "00011111" when '1',
                  decremented_c_out when '0',
                  (others => 'X') when others;
    
-- ***************************************************
-- *                     R2                           *
-- ***************************************************
        process(i_clk, i_rst)
        begin
            if (i_rst = '1') then
                c_out <= "00000000";
            elsif i_clk'event and i_clk = '1' then
                if i_start = '1' then
                    if r2_load = '1' then
                        c_out <= m2;
                    end if;
                elsif i_start = '0' then
                    c_out <= "00000000";
                end if;
            end if;
        end process;
    
-- ***************************************************
-- *                     CN                           *
-- ***************************************************
        process(i_clk, i_rst)
        begin
            if (i_rst = '1') then
                m3 <= (others => '0'); --all'inizio viene portato a 0 il contatore
            elsif i_clk'event and i_clk = '1' then
                if i_start = '1' and cn_incr = '1' then
                    m3 <= m3 + "0000000001"; 
                elsif i_start = '0' then --anche per cicli di calcolo successivi senza reset, il contatore viene azzerato
                    m3 <= (others => '0');
                end if;
            end if;
        end process;
    
-- ***************************************************
-- *                     M3 - SLL                    *
-- ***************************************************
        -- Shift logical left di 1 bit per moltiplicare per 2
        --cn_out viene utilizzato per calcolare spiazzamento dal base address
        with i_rst select
            cn_out <= (m3(m3'HIGH-1 downto 0) & "0") when '0',
                      (others => '0') when others;
-- ***************************************************
-- *                     O_END                       *
-- ***************************************************
        process(i_clk, i_rst)
        begin     
            if (i_rst = '1') then
                o_end <= '0';
            elsif i_clk'event and i_clk = '1' then
                if i_start = '1' then
                    if unsigned(m3) = unsigned(i_k) then --m3 sta contando il numero di W lette
                        o_end <= '1';
                    else
                        o_end <= '0';
                    end if;
                end if;
            end if;
        end process;
    
-- ***************************************************
-- *                     SUM                         *
-- ***************************************************
        with i_rst select
            sum <= std_logic_vector(unsigned(cn_out) + unsigned(i_add)) when '0',
                   (others => '0') when others;
    
        with cred_w select
            o_mem_addr <= sum when '0',
                          sum + "1" when '1',
                          (others => 'X') when others;
end architecture;