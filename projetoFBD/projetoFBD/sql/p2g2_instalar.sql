-- Projeto FBD - Pokedex | Instalacao completa na base de dados p2g2
-- Juncao de ddl.sql + dml.sql + programacao.sql. Correr uma vez, numa BD sem estas tabelas.

USE p2g2;
GO
-- Protecao: se a BD ativa nao for a p2g2, nada do resto e executado
IF DB_NAME() <> 'p2g2' SET NOEXEC ON;
GO

-- Geracao: nome (PK), ano
CREATE TABLE geracao (
    nome    VARCHAR(50)  NOT NULL,
    ano     SMALLINT     NOT NULL,
    CONSTRAINT PK_geracao PRIMARY KEY (nome)
);
GO

-- Tipo: nome (PK)
CREATE TABLE tipo (
    nome    VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_tipo PRIMARY KEY (nome)
);
GO

-- Habilidade: nome (PK), descricao
CREATE TABLE habilidade (
    nome        VARCHAR(50)  NOT NULL,
    descricao   VARCHAR(500) NOT NULL,
    CONSTRAINT PK_habilidade PRIMARY KEY (nome)
);
GO

-- Cadeia evolutiva: id (PK), nome
CREATE TABLE cadeia_evolutiva (
    id      INT           NOT NULL,
    nome    VARCHAR(50)   NOT NULL,
    CONSTRAINT PK_cadeia_evolutiva PRIMARY KEY (id)
);
GO

-- Pokemon: numero_pokedex (PK), nome, altura, peso, categoria,
--          hp, ataque, defesa, ataque_especial, defesa_especial, velocidade
-- FKs: contido -> geracao (1:N, participacao total),
--      tipo primario (1:N, participacao total), tipo secundario (1:N, opcional)
CREATE TABLE pokemon (
    numero_pokedex    INT           NOT NULL,
    nome              VARCHAR(50)   NOT NULL,
    altura            DECIMAL(5,2)  NOT NULL,
    peso              DECIMAL(5,2)  NOT NULL,
    categoria         VARCHAR(50)   NOT NULL,
    geracao_nome      VARCHAR(50)   NOT NULL,
    tipo_primario     VARCHAR(50)   NOT NULL,
    tipo_secundario   VARCHAR(50)       NULL,
    hp                INT           NOT NULL,
    ataque            INT           NOT NULL,
    defesa            INT           NOT NULL,
    ataque_especial   INT           NOT NULL,
    defesa_especial   INT           NOT NULL,
    velocidade        INT           NOT NULL,
    CONSTRAINT PK_pokemon PRIMARY KEY (numero_pokedex),
    CONSTRAINT UQ_pokemon_nome UNIQUE (nome),
    CONSTRAINT FK_pokemon_geracao FOREIGN KEY (geracao_nome)
        REFERENCES geracao (nome),
    CONSTRAINT FK_pokemon_tipo_primario FOREIGN KEY (tipo_primario)
        REFERENCES tipo (nome),
    CONSTRAINT FK_pokemon_tipo_secundario FOREIGN KEY (tipo_secundario)
        REFERENCES tipo (nome),
    -- Um Pokemon nao pode ter o mesmo Tipo como primario e secundario
    CONSTRAINT CK_pokemon_tipos CHECK (tipo_secundario IS NULL OR tipo_secundario <> tipo_primario)
);
GO

-- Movimento: nome (PK), categoria, poder, precisao
-- FK: "e do tipo" -> tipo (1:N, participacao total)
CREATE TABLE movimento (
    nome        VARCHAR(50)   NOT NULL,
    categoria   VARCHAR(30)   NOT NULL,
    poder       INT           NULL,
    precisao    INT           NULL,
    tipo_nome   VARCHAR(50)   NOT NULL,
    CONSTRAINT PK_movimento PRIMARY KEY (nome),
    CONSTRAINT CK_movimento_categoria CHECK (categoria IN ('Physical', 'Special', 'Status')),
    CONSTRAINT FK_movimento_tipo FOREIGN KEY (tipo_nome)
        REFERENCES tipo (nome)
);
GO

-- Evolucao: entidade fraca identificada por pokemon ("anterior")
-- FK total para cadeia_evolutiva (relacao "pertence")
-- numero_pokedex_seguinte: Pokemon em que evolui
CREATE TABLE evolucao (
    numero_pokedex_anterior  INT           NOT NULL,
    cadeia_evolutiva_id      INT           NOT NULL,
    condicao                 VARCHAR(200)  NOT NULL,
    numero_pokedex_seguinte  INT           NOT NULL,
    CONSTRAINT PK_evolucao PRIMARY KEY (numero_pokedex_anterior, condicao),
    CONSTRAINT FK_evolucao_anterior FOREIGN KEY (numero_pokedex_anterior)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    -- sem CASCADE: o SQL Server nao permite dois caminhos de cascade para pokemon
    -- (as evolucoes em que e "seguinte" sao apagadas em sp_remover_pokemon)
    CONSTRAINT FK_evolucao_seguinte FOREIGN KEY (numero_pokedex_seguinte)
        REFERENCES pokemon (numero_pokedex),
    -- Um Pokemon nao pode evoluir para si proprio
    CONSTRAINT CK_evolucao_seguinte CHECK (numero_pokedex_seguinte <> numero_pokedex_anterior),
    CONSTRAINT FK_evolucao_cadeia FOREIGN KEY (cadeia_evolutiva_id)
        REFERENCES cadeia_evolutiva (id)
);
GO

-- "possui": Pokemon (N) <-> Habilidade (M)
CREATE TABLE pokemon_habilidade (
    numero_pokedex    INT          NOT NULL,
    habilidade_nome   VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_pokemon_habilidade PRIMARY KEY (numero_pokedex, habilidade_nome),
    CONSTRAINT FK_ph_pokemon FOREIGN KEY (numero_pokedex)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    CONSTRAINT FK_ph_habilidade FOREIGN KEY (habilidade_nome)
        REFERENCES habilidade (nome)
);
GO

-- "aprende": Pokemon (N) <-> Movimento (M), com atributos nivel e metodo
CREATE TABLE pokemon_movimento (
    numero_pokedex    INT          NOT NULL,
    movimento_nome    VARCHAR(50)  NOT NULL,
    nivel             INT              NULL,
    metodo            VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_pokemon_movimento PRIMARY KEY (numero_pokedex, movimento_nome, metodo),
    CONSTRAINT CK_pm_metodo CHECK (metodo IN ('Level Up', 'TM', 'Evolution')),
    -- nivel obrigatorio em 'Level Up', NULL em 'TM'
    CONSTRAINT CK_pm_nivel CHECK ((nivel IS NULL OR nivel BETWEEN 1 AND 100)
        AND (metodo <> 'Level Up' OR nivel IS NOT NULL)
        AND (metodo <> 'TM' OR nivel IS NULL)),
    CONSTRAINT FK_pm_pokemon FOREIGN KEY (numero_pokedex)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    CONSTRAINT FK_pm_movimento FOREIGN KEY (movimento_nome)
        REFERENCES movimento (nome)
);
GO

INSERT INTO geracao(nome, ano) VALUES 
('Kanto',1996),
('Johto', 1999),
('Hoenn',2002),
('Sinnoh',2006),
('Unova',2010),
('Kalos',2013);

INSERT INTO tipo(nome) VALUES
('Normal'),
('Fire'),
('Water'),
('Grass'),
('Electric'),
('Ice'),
('Fighting'),
('Poison'),
('Ground'),
('Flying'),
('Psychic'),
('Bug'),
('Rock'),
('Ghost'),
('Dragon'),
('Dark'),
('Steel'),
('Fairy');

INSERT INTO habilidade(nome, descricao) VALUES 
('Overgrow','Com o Hp a 1/3 ou menos, os golpes do tipo Grass ganham +50% de poder.'),
('Blaze','Com o Hp a 1/3 ou menos, os golpes do tipo Fire ganham +50% de poder'),
('Torrent','Com o Hp a 1/3 ou menos, os golpes de tipo Water ganham +50% de poder'),
('Shield Dust','Não sofre os efeitos secundários dos golpes que recebe'),
('Shed Skin','No fim de cada turno, tem 1/3 de probabilidade de curar uma alteração de estado'),
('Compound Eyes','A precisão dos seus golpes sobe 30%'),
('Synchronize','Se ficar envenenado, paralisado ou queimado, passa o mesmo estado para o adversário'),
('Run Away','Consegue sempre fugir de batalhas com animais selvagens'),
('Water Absorb','Golpes do tipo Water curam 1/4 do HP em vez de causarem dano'),
('Volt Absorb','Golpes do tipo Electric curam 1/4 de HP em vez de causarem dano'),
('Flash Fire','É imune a golpes do tipo Fire. Se for atingido por um, os seus golpes Fire ganham +50% do poder'),
('Leaf Guard','Com o sol não sofre alterações do estado'),
('Snow Cloak','Com granizo ou neve, a evasão sobe 20%'),
('Cute Charm','Golpes de contacto que recebe têm 30% de probabilidade de apaixonar o atacante'),
('Static','Golpes de contacto que recebe têm 30% de probabilidade de paralisar o atacante'),
('Intimidate','Ao entrar em batalha, baixa 1 nível o Ataque dos adversários'),
('Keen Eye','A precisão não pode ser baixada e ignora as subidas de evasão do adversário'),
('Rivalry','Faz +25% de dano a Pokémon do mesmo género e -25% aos do género oposto'),
('Sturdy','Com o HP cheio, não pode ser derrotado de um só golpe. É imune a golpes de KO instantâneo'),
('Swift Swim','Com chuva, a velocidade duplica'),
('Swarm','Com o HP a 1/3 ou menos, os golpes do tipo Bug ganham +50% de poder.');

INSERT INTO movimento(nome, categoria, poder, precisao, tipo_nome) VALUES 
('Vine Whip','Physical',45,100,'Grass'),
('Razor Leaf','Physical',55,95,'Grass'),
('Solar Beam','Special',120,100,'Grass'),
('Ember','Special',40,100,'Fire'),
('Flamethrower','Special',90,100,'Fire'),
('Flare Blitz','Physical',120,100,'Fire'),
('Water Gun','Special',40,100,'Water'),
('Water Pulse','Special',60,100,'Water'),
('Hydro Pump','Special',110,80,'Water'),
('Tackle','Physical',40,100,'Normal'),
('Harden','Status',NULL,NULL,'Normal'),
('Bug Buzz','Special',90,100,'Bug'),
('Teleport','Status',NULL,NULL,'Psychic'),
('Confusion','Special',50,100,'Psychic'),
('Psychic','Special',90,100,'Psychic'),
('Magical Leaf','Special',60,NULL,'Grass'),
('Body Slam','Physical',85,100,'Normal'),
('Petal Dance','Special',120,100,'Grass'),
('Smokescreen','Status',NULL,100,'Normal'),
('Flame Wheel','Physical',60,100,'Fire'),
('Eruption','Special',150,100,'Fire'),
('Bite','Physical',60,100,'Dark'),
('Ice Fang','Physical',65,95,'Ice'),
('Aqua Tail','Physical',90,90,'Water'),
('Quick Attack','Physical',40,100,'Normal'),
('Surf','Special',90,100,'Water'),
('Pin Missile','Physical',25,95,'Bug'),
('Fire Fang','Physical',65,95,'Fire'),
('Psybeam','Special',65,100,'Psychic'),
('Dark Pulse','Special',80,100,'Dark'),
('Leaf Blade','Physical',90,100,'Grass'),
('Ice Beam','Special',90,100,'Ice'),
('Moonblast','Special',95,100,'Fairy'),
('Thunder Shock','Special',40,100,'Electric'),
('Thunderbolt','Special',90,100,'Electric'),
('Thunder','Special',110,70,'Electric'),
('Absorb','Special',20,100,'Grass'),
('Fury Cutter','Physical',40,95,'Bug'),
('Leaf Storm','Special',130,90,'Grass'),
('Peck','Physical',35,100,'Flying'),
('Double Kick','Physical',30,100,'Fighting'),
('Blaze Kick','Physical',85,90,'Fire'),
('Mud-Slap','Special',20,100,'Ground'),
('Mud Shot','Special',55,95,'Ground'),
('Earthquake','Physical',100,100,'Ground'),
('Howl','Status',NULL,NULL,'Normal'),
('Crunch','Physical',80,100,'Dark'),
('Withdraw','Status',NULL,NULL,'Water'),
('Seed Bomb','Physical',80,100,'Grass'),
('Wood Hammer','Physical',120,100,'Grass'),
('Scratch','Physical',40,100,'Normal'),
('Mach Punch','Physical',40,100,'Fighting'),
('Close Combat','Physical',120,100,'Fighting'),
('Pound','Physical',40,100,'Normal'),
('Bubble Beam','Special',65,100,'Water'),
('Flash Cannon','Special',80,100,'Steel'),
('Wing Attack','Physical',60,100,'Flying'),
('Aerial Ace','Physical',60,NULL,'Flying'),
('Brave Bird','Physical',120,100,'Flying'),
('Spark','Physical',65,100,'Electric'),
('Thunder Fang','Physical',65,95,'Electric'),
('Wild Charge','Physical',90,100,'Electric'),
('Leaf Tornado','Special',65,90,'Grass'),
('Wrap','Physical',15,90,'Normal'),
('Giga Drain','Special',75,100,'Grass'),
('Flame Charge','Physical',50,100,'Fire'),
('Arm Thrust','Physical',15,100,'Fighting'),
('Head Smash','Physical',150,80,'Rock'),
('Razor Shell','Physical',75,95,'Water'),
('Aqua Jet','Physical',40,100,'Water'),
('Megahorn','Physical',120,85,'Bug'),
('Rock Throw','Physical',50,90,'Rock'),
('Rock Slide','Physical',75,90,'Rock'),
('Stone Edge','Physical',100,80,'Rock'),
('Supersonic','Status',NULL,55,'Normal'),
('Muddy Water','Special',90,85,'Water'),
('Hyper Voice','Special',90,100,'Normal'),
('String Shot','Status',NULL,95,'Bug'),
('Protect','Status',NULL,NULL,'Normal'),
('X-Scissor','Physical',80,100,'Bug');

INSERT INTO cadeia_evolutiva(id, nome) VALUES 
(1,'Linha Evolutiva do Bulbasaur'),
(2,'Linha Evolutiva do Charmander'),
(3,'Linha Evolutiva do Squirtle'),
(4,'Linha Evolutiva do Caterpie'),
(5,'Linha Evolutiva do Abra'),
(6,'Linha Evolutiva do Chikorita'),
(7,'Linha Evolutiva do Cyndaquil'),
(8,'Linha Evolutiva do Totodile'),
(9,'Linha Evolutiva do Eevee'),
(10,'Linha Evolutiva do Pikachu'),
(11,'Linha Evolutiva do Treecko'),
(12,'Linha Evolutiva do Torchic'),
(13,'Linha Evolutiva do Mudkip'),
(14,'Linha Evolutiva do Poochyena'),
(15,'Linha Evolutiva do Turtwig'),
(16,'Linha Evolutiva do Chimchar'),
(17,'Linha Evolutiva do Piplup'),
(18,'Linha Evolutiva do Starly'),
(19,'Linha Evolutiva do Shinx'),
(20,'Linha Evolutiva do Snivy'),
(21,'Linha Evolutiva do Tepig'),
(22,'Linha Evolutiva do Oshawott'),
(23,'Linha Evolutiva do Roggenrola'),
(24,'Linha Evolutiva do Tympole'),
(25,'Linha Evolutiva do Sewaddle');

INSERT INTO pokemon(numero_pokedex, nome, altura, peso, categoria, geracao_nome, tipo_primario, tipo_secundario, hp, ataque, defesa, ataque_especial, defesa_especial, velocidade) VALUES 
(0001,'Bulbasaur',0.7,6.9,'Seed','Kanto','Grass','Poison',45,49,49,65,65,45),
(0002,'Ivysaur',1.0,13.0,'Seed','Kanto','Grass','Poison',60,62,63,80,80,60),
(0003,'Venusaur',2.0,100.0,'Seed','Kanto','Grass','Poison',80,82,83,100,100,80),
(0004,'Charmander',0.6,8.5,'Lizard','Kanto','Fire',NULL,39,52,43,60,50,65),
(0005,'Charmeleon',1.1,19.0,'Flame','Kanto','Fire',NULL,58,64,58,80,65,80),
(0006,'Charizard',1.7,90.5,'Flame','Kanto','Fire','Flying',78,84,78,109,85,100),
(0007,'Squirtle',0.5,9.0,'Tiny Turtle','Kanto','Water',NULL,44,48,65,50,64,43),
(0008,'Wartortle',1.0,22.5,'Turtle','Kanto','Water',NULL,59,63,80,65,80,58),
(0009,'Blastoise',1.6,85.5,'Shellfish','Kanto','Water',NULL,79,83,100,85,105,78),
(0010,'Caterpie',0.3,2.9,'Worm','Kanto','Bug',NULL,45,30,35,20,20,45),
(0011,'Metapod',0.7,9.9,'Cocoon','Kanto','Bug',NULL,50,20,55,25,25,30),
(0012,'Butterfree',1.1,32.0,'Butterfly','Kanto','Bug','Flying',60,45,50,90,80,70),
(0063,'Abra',0.9,19.5,'Psi','Kanto','Psychic',NULL,25,20,15,105,55,90),
(0064,'Kadabra',1.3,56.5,'Psi','Kanto','Psychic',NULL,40,35,30,120,70,105),
(0065,'Alakazam',1.5,48.0,'Psi','Kanto','Psychic',NULL,55,50,45,135,95,120),
(0152,'Chikorita',0.9,6.4,'Leaf','Johto','Grass',NULL,45,49,65,49,65,45),
(0153,'Bayleef',1.2,15.8,'Leaf','Johto','Grass',NULL,60,62,80,63,80,60),
(0154,'Meganium',1.8,100.5,'Herb','Johto','Grass',NULL,80,82,100,83,100,80),
(0155,'Cyndaquil',0.5,7.9,'Fire Mouse','Johto','Fire',NULL,39,52,43,60,50,65),
(0156,'Quilava',0.9,19.0,'Volcano','Johto','Fire',NULL,58,64,58,80,65,80),
(0157,'Typhlosion',1.7,79.5,'Volcano','Johto','Fire',NULL,78,84,78,109,85,100),
(0158,'Totodile',0.6,9.5,'Big Jaw','Johto','Water',NULL,50,65,64,44,48,43),
(0159,'Croconaw',1.1,25.0,'Big Jaw','Johto','Water',NULL,65,80,80,59,63,58),
(0160,'Feraligatr',2.3,88.8,'Big Jaw','Johto','Water',NULL,85,105,100,79,83,78),
(0133,'Eevee',0.3,6.5,'Evolution','Kanto','Normal',NULL,55,55,50,45,65,55),
(0134,'Vaporeon',1.0,29.0,'Bubble Jet','Kanto','Water',NULL,130,65,60,110,95,65),
(0135,'Jolteon',0.8,24.5,'Lightning','Kanto','Electric',NULL,65,65,60,110,95,130),
(0136,'Flareon',0.9,25.0,'Flame','Kanto','Fire',NULL,65,130,60,95,110,65),
(0196,'Espeon',0.9,26.5,'Sun','Johto','Psychic',NULL,65,65,60,130,95,110),
(0197,'Umbreon',1.0,27.0,'Moonlight','Johto','Dark',NULL,95,65,110,60,130,65),
(0470,'Leafeon',1.0,25.5,'Verdant','Sinnoh','Grass',NULL,65,110,130,60,65,95),
(0471,'Glaceon',0.8,25.9,'Fresh Snow','Sinnoh','Ice',NULL,65,60,110,130,95,65),
(0700,'Sylveon',1.0,23.5,'Intertwining','Kalos','Fairy',NULL,95,65,65,110,130,60),
(0172,'Pichu',0.3,2.0,'Tiny Mouse','Johto','Electric',NULL,20,40,15,35,35,60),
(0025,'Pikachu',0.4,6.0,'Mouse','Kanto','Electric',NULL,35,55,40,50,50,90),
(0026,'Raichu',0.8,30.0,'Mouse','Kanto','Electric',NULL,60,90,55,90,80,110),
(0252,'Treecko',0.5,5.0,'Wood Gecko','Hoenn','Grass',NULL,40,45,35,65,55,70),
(0253,'Grovyle',0.9,21.6,'Wood Gecko','Hoenn','Grass',NULL,50,65,45,85,65,95),
(0254,'Sceptile',1.7,52.2,'Forest','Hoenn','Grass',NULL,70,85,65,105,85,120),
(0255,'Torchic',0.4,2.5,'Chick','Hoenn','Fire',NULL,45,60,40,70,50,45),
(0256,'Combusken',0.9,19.5,'Young Fowl','Hoenn','Fire','Fighting',60,85,60,85,60,55),
(0257,'Blaziken',1.9,52.0,'Blaze','Hoenn','Fire','Fighting',80,120,70,110,70,80),
(0258,'Mudkip',0.4,7.6,'Mud Fish','Hoenn','Water',NULL,50,70,50,50,50,40),
(0259,'Marshtomp',0.7,28.0,'Mud Fish','Hoenn','Water','Ground',70,85,70,60,70,50),
(0260,'Swampert',1.5,81.9,'Mud Fish','Hoenn','Water','Ground',100,110,90,85,90,60),
(0261,'Poochyena',0.5,13.6,'Bite','Hoenn','Dark',NULL,35,55,35,30,30,35),
(0262,'Mightyena',1.0,37.0,'Bite','Hoenn','Dark',NULL,70,90,70,60,60,70),
(0387,'Turtwig',0.4,10.2,'Tiny Leaf','Sinnoh','Grass',NULL,55,68,64,45,55,31),
(0388,'Grotle',1.1,97.0,'Grove','Sinnoh','Grass',NULL,75,89,85,55,65,36),
(0389,'Torterra',2.2,310.0,'Continent','Sinnoh','Grass','Ground',95,109,105,75,85,56),
(0390,'Chimchar',0.5,6.2,'Chimp','Sinnoh','Fire',NULL,44,58,44,58,44,61),
(0391,'Monferno',0.9,22.0,'Playful','Sinnoh','Fire','Fighting',64,78,52,78,52,81),
(0392,'Infernape',1.2,55.0,'Flame','Sinnoh','Fire','Fighting',76,104,71,104,71,108),
(0393,'Piplup',0.4,5.2,'Penguin','Sinnoh','Water',NULL,53,51,53,61,56,40),
(0394,'Prinplup',0.8,23.0,'Penguin','Sinnoh','Water',NULL,64,66,68,81,76,50),
(0395,'Empoleon',1.7,84.5,'Emperor','Sinnoh','Water','Steel',84,86,88,111,101,60),
(0396,'Starly',0.3,2.0,'Starling','Sinnoh','Normal','Flying',40,55,30,30,30,60),
(0397,'Staravia',0.6,15.5,'Starling','Sinnoh','Normal','Flying',55,75,50,40,40,80),
(0398,'Staraptor',1.2,24.9,'Predator','Sinnoh','Normal','Flying',85,120,70,50,60,100),
(0403,'Shinx',0.5,9.5,'Flash','Sinnoh','Electric',NULL,45,65,34,40,34,45),
(0404,'Luxio',0.9,30.5,'Spark','Sinnoh','Electric',NULL,60,85,49,60,49,60),
(0405,'Luxray',1.4,42.0,'Gleam Eyes','Sinnoh','Electric',NULL,80,120,79,95,79,70),
(0495,'Snivy',0.6,8.1,'Grass Snake','Unova','Grass',NULL,45,45,55,45,55,63),
(0496,'Servine',0.8,16.0,'Grass Snake','Unova','Grass',NULL,60,60,75,60,75,83),
(0497,'Serperior',3.3,63.0,'Regal','Unova','Grass',NULL,75,75,95,75,95,113),
(0498,'Tepig',0.5,9.9,'Fire Pig','Unova','Fire',NULL,65,63,45,45,45,45),
(0499,'Pignite',1.0,55.5,'Fire Pig','Unova','Fire','Fighting',90,93,55,70,55,55),
(0500,'Emboar',1.6,150.0,'Mega Fire Pig','Unova','Fire','Fighting',110,123,65,100,65,65),
(0501,'Oshawott',0.5,5.9,'Sea Otter','Unova','Water',NULL,55,55,45,63,45,45),
(0502,'Dewott',0.8,24.5,'Discipline','Unova','Water',NULL,75,75,60,83,60,60),
(0503,'Samurott',1.5,94.6,'Formidable','Unova','Water',NULL,95,100,85,108,70,70),
(0524,'Roggenrola',0.4,18.0,'Mantle','Unova','Rock',NULL,55,75,85,25,25,15),
(0525,'Boldore',0.9,102.0,'Ore','Unova','Rock',NULL,70,105,105,50,40,20),
(0526,'Gigalith',1.7,260.0,'Compressed','Unova','Rock',NULL,85,135,130,60,80,25),
(0535,'Tympole',0.5,4.5,'Tadpole','Unova','Water',NULL,50,50,40,50,40,64),
(0536,'Palpitoad',0.8,17.0,'Vibration','Unova','Water','Ground',75,65,55,65,55,69),
(0537,'Seismitoad',1.5,62.0,'Vibration','Unova','Water','Ground',105,95,75,85,75,74),
(0540,'Sewaddle',0.3,2.5,'Sewing','Unova','Bug','Grass',45,53,70,40,60,42),
(0541,'Swadloon',0.5,7.3,'Leaf-Wrapped','Unova','Bug','Grass',55,63,90,50,80,42),
(0542,'Leavanny',1.2,20.5,'Nurturing','Unova','Bug','Grass',75,103,80,70,80,92);

INSERT INTO evolucao (numero_pokedex_anterior,cadeia_evolutiva_id,condicao,numero_pokedex_seguinte) VALUES 
(0001,1,'25 Doces',0002),
(0002,1,'100 Doces',0003),
(0004,2,'25 Doces',0005),
(0005,2,'100 Doces',0006),
(0007,3,'25 Doces',0008),
(0008,3,'100 Doces',0009),
(0010,4,'12 Doces',0011),
(0011,4,'50 Doces',0012),
(0063,5,'25 Doces',0064),
(0064,5,'100 Doces',0065),
(0152,6,'25 Doces',0153),
(0153,6,'100 Doces',0154),
(0155,7,'25 Doces',0156),
(0156,7,'100 Doces',0157),
(0158,8,'25 Doces',0159),
(0159,8,'100 Doces',0160),
(0133,9,'25 Doces Rainer',0134),
(0133,9,'25 Doces Sparky',0135),
(0133,9,'25 Doces Pyro',0136),
(0133,9,'25 Doces Sakura',0196),
(0133,9,'25 Doces Tamao',0197),
(0133,9,'25 Doces Linnea',0470),
(0133,9,'25 Doces Rea',0471),
(0133,9,'25 Doces Kira',0700),
(0172,10,'25 Doces',0025),
(0025,10,'50 Doces',0026),
(0252,11,'25 Doces',0253),
(0253,11,'100 Doces',0254),
(0255,12,'25 Doces',0256),
(0256,12,'100 Doces',0257),
(0258,13,'25 Doces',0259),
(0259,13,'100 Doces',0260),
(0261,14,'50 Doces',0262),
(0387,15,'25 Doces',0388),
(0388,15,'100 Doces',0389),
(0390,16,'25 Doces',0391),
(0391,16,'100 Doces',0392),
(0393,17,'25 Doces',0394),
(0394,17,'100 Doces',0395),
(0396,18,'25 Doces',0397),
(0397,18,'100 Doces',0398),
(0403,19,'25 Doces',0404),
(0404,19,'100 Doces',0405),
(0495,20,'25 Doces',0496),
(0496,20,'100 Doces',0497),
(0498,21,'25 Doces',0499),
(0499,21,'100 Doces',0500),
(0501,22,'25 Doces',0502),
(0502,22,'100 Doces',0503),
(0524,23,'50 Doces',0525),
(0525,23,'200 Doces',0526),
(0535,24,'25 Doces',0536),
(0536,24,'100 Doces',0537),
(0540,25,'25 Doces',0541),
(0541,25,'100 Doces',0542);

INSERT INTO pokemon_habilidade(numero_pokedex, habilidade_nome) VALUES 
(0001,'Overgrow'),
(0002,'Overgrow'),
(0003,'Overgrow'),
(0004,'Blaze'),
(0005,'Blaze'),
(0006,'Blaze'),
(0007,'Torrent'),
(0008,'Torrent'),
(0009,'Torrent'),
(0010,'Shield Dust'),
(0011,'Shed Skin'),
(0012,'Compound Eyes'),
(0063,'Synchronize'),
(0064,'Synchronize'),
(0065,'Synchronize'),
(0152,'Overgrow'),
(0153,'Overgrow'),
(0154,'Overgrow'),
(0155,'Blaze'),
(0156,'Blaze'),
(0157,'Blaze'),
(0158,'Torrent'),
(0159,'Torrent'),
(0160,'Torrent'),
(0133,'Run Away'),
(0134,'Water Absorb'),
(0135,'Volt Absorb'),
(0136,'Flash Fire'),
(0196,'Synchronize'),
(0197,'Synchronize'),
(0470,'Leaf Guard'),
(0471,'Snow Cloak'),
(0700,'Cute Charm'),
(0172,'Static'),
(0025,'Static'),
(0026,'Static'),
(0252,'Overgrow'),
(0253,'Overgrow'),
(0254,'Overgrow'),
(0255,'Blaze'),
(0256,'Blaze'),
(0257,'Blaze'),
(0258,'Torrent'),
(0259,'Torrent'),
(0260,'Torrent'),
(0261,'Run Away'),
(0262,'Intimidate'),
(0387,'Overgrow'),
(0388,'Overgrow'),
(0389,'Overgrow'),
(0390,'Blaze'),
(0391,'Blaze'),
(0392,'Blaze'),
(0393,'Torrent'),
(0394,'Torrent'),
(0395,'Torrent'),
(0396,'Keen Eye'),
(0397,'Intimidate'),
(0398,'Intimidate'),
(0403,'Rivalry'),
(0404,'Rivalry'),
(0405,'Rivalry'),
(0495,'Overgrow'),
(0496,'Overgrow'),
(0497,'Overgrow'),
(0498,'Blaze'),
(0499,'Blaze'),
(0500,'Blaze'),
(0501,'Torrent'),
(0502,'Torrent'),
(0503,'Torrent'),
(0524,'Sturdy'),
(0525,'Sturdy'),
(0526,'Sturdy'),
(0535,'Swift Swim'),
(0536,'Swift Swim'),
(0537,'Swift Swim'),
(0540,'Swarm'),
(0541,'Leaf Guard'),
(0542,'Swarm');

INSERT INTO pokemon_movimento(numero_pokedex, movimento_nome, nivel, metodo) VALUES 
(0001,'Vine Whip',3,'Level Up'),
(0002,'Razor Leaf',12,'Level Up'),
(0003,'Solar Beam',58,'Level Up'),
(0004,'Ember',4,'Level Up'),
(0005,'Flamethrower',30,'Level Up'),
(0006,'Flare Blitz',62,'Level Up'),
(0007,'Water Gun',3,'Level Up'),
(0008,'Water Pulse',15,'Level Up'),
(0009,'Hydro Pump',60,'Level Up'),
(0010,'Tackle',1,'Level Up'),
(0011,'Harden',1,'Level Up'),
(0012,'Bug Buzz',28,'Level Up'),
(0063,'Teleport',1,'Level Up'),
(0064,'Confusion',1,'Level Up'),
(0065,'Psychic',NULL,'TM'),
(0152,'Magical Leaf',20,'Level Up'),
(0153,'Body Slam',NULL,'Evolution'),
(0154,'Petal Dance',32,'Level Up'),
(0155,'Smokescreen',6,'Level Up'),
(0156,'Flame Wheel',20,'Level Up'),
(0157,'Eruption',74,'Level Up'),
(0158,'Bite',13,'Level Up'),
(0159,'Ice Fang',24,'Level Up'),
(0160,'Aqua Tail',50,'Level Up'),
(0133,'Quick Attack',10,'Level Up'),
(0134,'Surf',NULL,'TM'),
(0135,'Pin Missile',25,'Level Up'),
(0136,'Fire Fang',20,'Level Up'),
(0196,'Psybeam',20,'Level Up'),
(0197,'Dark Pulse',NULL,'TM'),
(0470,'Leaf Blade',45,'Level Up'),
(0471,'Ice Beam',NULL,'TM'),
(0700,'Moonblast',45,'Level Up'),
(0172,'Thunder Shock',1,'Level Up'),
(0025,'Thunderbolt',36,'Level Up'),
(0026,'Thunder',NULL,'TM'),
(0252,'Absorb',5,'Level Up'),
(0253,'Fury Cutter',16,'Evolution'),
(0254,'Leaf Storm',57,'Level Up'),
(0255,'Peck',14,'Level Up'),
(0256,'Double Kick',16,'Evolution'),
(0257,'Blaze Kick',36,'Evolution'),
(0258,'Mud-Slap',9,'Level Up'),
(0259,'Mud Shot',16,'Evolution'),
(0260,'Earthquake',NULL,'TM'),
(0261,'Howl',4,'Level Up'),
(0262,'Crunch',47,'Level Up'),
(0387,'Withdraw',5,'Level Up'),
(0388,'Seed Bomb',NULL,'TM'),
(0389,'Wood Hammer',1,'Level Up'),
(0390,'Scratch',1,'Level Up'),
(0391,'Mach Punch',14,'Evolution'),
(0392,'Close Combat',41,'Level Up'),
(0393,'Pound',1,'Level Up'),
(0394,'Bubble Beam',15,'Level Up'),
(0395,'Flash Cannon',NULL,'TM'),
(0396,'Wing Attack',13,'Level Up'),
(0397,'Aerial Ace',NULL,'TM'),
(0398,'Brave Bird',49,'Level Up'),
(0403,'Spark',13,'Level Up'),
(0404,'Thunder Fang',29,'Level Up'),
(0405,'Wild Charge',NULL,'TM'),
(0495,'Leaf Tornado',16,'Level Up'),
(0496,'Wrap',10,'Level Up'),
(0497,'Giga Drain',NULL,'TM'),
(0498,'Flame Charge',15,'Level Up'),
(0499,'Arm Thrust',17,'Evolution'),
(0500,'Head Smash',25,'Level Up'),
(0501,'Razor Shell',50,'Level Up'),
(0502,'Aqua Jet',17,'Level Up'),
(0503,'Megahorn',25,'Level Up'),
(0524,'Rock Throw',1,'Level Up'),
(0525,'Rock Slide',NULL,'TM'),
(0526,'Stone Edge',30,'Level Up'),
(0535,'Supersonic',42,'Level Up'),
(0536,'Muddy Water',9,'Level Up'),
(0537,'Hyper Voice',1,'Level Up'),
(0540,'String Shot',53,'Level Up'),
(0541,'Protect',20,'Evolution'),
(0542,'X-Scissor',NULL,'TM');
GO

-- Projeto FBD - Pokedex | Middleware: indices, views, UDFs, stored procedures e triggers
-- Correr depois de ddl.sql e dml.sql. Pode ser corrido varias vezes.


/* ============================ INDICES ============================ */
-- Indices nas chaves estrangeiras (usadas nos JOINs e pesquisas)
-- pokemon.nome nao precisa de indice: a restricao UQ_pokemon_nome ja cria um
DROP INDEX IF EXISTS IX_pokemon_nome            ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_tipo_primario   ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_geracao         ON pokemon;
DROP INDEX IF EXISTS IX_pm_movimento            ON pokemon_movimento;
DROP INDEX IF EXISTS IX_ph_habilidade           ON pokemon_habilidade;
DROP INDEX IF EXISTS IX_evolucao_cadeia         ON evolucao;
DROP INDEX IF EXISTS IX_pokemon_tipo_secundario ON pokemon;
DROP INDEX IF EXISTS IX_movimento_tipo          ON movimento;
DROP INDEX IF EXISTS IX_evolucao_seguinte       ON evolucao;
GO
CREATE INDEX IX_pokemon_tipo_primario ON pokemon (tipo_primario);
CREATE INDEX IX_pokemon_geracao       ON pokemon (geracao_nome);
CREATE INDEX IX_pm_movimento          ON pokemon_movimento (movimento_nome);
CREATE INDEX IX_ph_habilidade         ON pokemon_habilidade (habilidade_nome);
CREATE INDEX IX_evolucao_cadeia       ON evolucao (cadeia_evolutiva_id);
CREATE INDEX IX_pokemon_tipo_secundario ON pokemon (tipo_secundario);
CREATE INDEX IX_movimento_tipo        ON movimento (tipo_nome);
CREATE INDEX IX_evolucao_seguinte     ON evolucao (numero_pokedex_seguinte);
GO

/* ============================= VIEWS ============================= */
-- Total de estatisticas base de um Pokemon (funcao escalar)
CREATE OR ALTER FUNCTION fn_total_stats (@numero INT)
RETURNS INT AS
BEGIN
    RETURN (SELECT hp + ataque + defesa + ataque_especial + defesa_especial + velocidade
            FROM pokemon WHERE numero_pokedex = @numero);
END
GO

-- Lista de Pokemon com os nomes de coluna usados na interface
CREATE OR ALTER VIEW vw_pokemon_lista AS
SELECT numero_pokedex AS [Nº], nome AS [Nome], tipo_primario AS [Tipo 1], tipo_secundario AS [Tipo 2],
       geracao_nome AS [Geração], categoria, altura, peso,
       hp, ataque, defesa, ataque_especial, defesa_especial, velocidade,
       dbo.fn_total_stats(numero_pokedex) AS [Total]
FROM pokemon;
GO

-- Movimentos aprendidos por cada Pokemon
CREATE OR ALTER VIEW vw_movimentos_pokemon AS
SELECT pm.numero_pokedex,
       m.nome AS [Movimento], m.tipo_nome AS [Tipo], m.categoria AS [Categoria],
       m.poder AS [Poder], m.precisao AS [Precisão], pm.nivel AS [Nível], pm.metodo AS [Método]
FROM pokemon_movimento pm
JOIN movimento m ON m.nome = pm.movimento_nome;
GO

/* ============================= UDFs ============================== */
-- Pesquisa de Pokemon por nome (inline table-valued function)
CREATE OR ALTER FUNCTION fn_pesquisar_pokemon (@texto VARCHAR(50))
RETURNS TABLE AS RETURN
    SELECT * FROM vw_pokemon_lista
    WHERE [Nome] LIKE '%' + ISNULL(@texto, '') + '%';
GO


/* ====================== STORED PROCEDURES ======================= */
-- Detalhes de um Pokemon: 3 result sets (habilidades, evolucoes, movimentos)
CREATE OR ALTER PROCEDURE sp_detalhes_pokemon @numero INT AS
BEGIN
    SET NOCOUNT ON;

    SELECT h.nome, h.descricao
    FROM pokemon_habilidade ph
    JOIN habilidade h ON h.nome = ph.habilidade_nome
    WHERE ph.numero_pokedex = @numero;

    SELECT p.nome, e.condicao
    FROM evolucao e
    JOIN pokemon p ON p.numero_pokedex = e.numero_pokedex_seguinte
    WHERE e.numero_pokedex_anterior = @numero;

    SELECT [Movimento], [Tipo], [Categoria], [Poder], [Precisão], [Nível], [Método]
    FROM vw_movimentos_pokemon
    WHERE numero_pokedex = @numero
    ORDER BY [Nível];
END
GO

-- Adiciona um Pokemon. O resto dos valores (nome, medidas, estatisticas) e validado em trg_pokemon_validar
-- Os textos tem 200 caracteres para o excesso ser recusado aqui, em vez de cortado sem aviso
CREATE OR ALTER PROCEDURE sp_adicionar_pokemon
    @numero INT, @nome VARCHAR(200), @categoria VARCHAR(200), @geracao VARCHAR(50),
    @tipo_primario VARCHAR(50), @tipo_secundario VARCHAR(50) = NULL,
    @altura DECIMAL(5,2), @peso DECIMAL(5,2),
    @hp INT, @ataque INT, @defesa INT, @ataque_especial INT, @defesa_especial INT, @velocidade INT
AS
BEGIN
    SET NOCOUNT ON;
    SET @nome = LTRIM(RTRIM(@nome));
    SET @categoria = LTRIM(RTRIM(@categoria));

    IF ISNULL(@nome, '') = '' OR ISNULL(@categoria, '') = ''
        THROW 50003, N'O nome e a categoria não podem ficar vazios.', 1;
    IF LEN(@nome) > 50 OR LEN(@categoria) > 50
        THROW 50003, N'O nome e a categoria têm no máximo 50 caracteres.', 1;
    IF NOT EXISTS (SELECT 1 FROM geracao WHERE nome = @geracao)
        THROW 50003, N'Essa geração não existe.', 1;
    IF NOT EXISTS (SELECT 1 FROM tipo WHERE nome = @tipo_primario)
       OR (@tipo_secundario IS NOT NULL AND NOT EXISTS (SELECT 1 FROM tipo WHERE nome = @tipo_secundario))
        THROW 50003, N'Esse tipo não existe.', 1;
    IF EXISTS (SELECT 1 FROM pokemon WHERE numero_pokedex = @numero)
        THROW 50003, N'Já existe um Pokémon com esse número.', 1;
    IF EXISTS (SELECT 1 FROM pokemon WHERE nome = @nome)
        THROW 50003, N'Já existe um Pokémon com esse nome.', 1;
    IF @tipo_secundario = @tipo_primario
        THROW 50003, N'Os dois tipos têm de ser diferentes.', 1;

    INSERT INTO pokemon (numero_pokedex, nome, altura, peso, categoria, geracao_nome, tipo_primario, tipo_secundario,
                         hp, ataque, defesa, ataque_especial, defesa_especial, velocidade)
    VALUES (@numero, @nome, @altura, @peso, @categoria, @geracao, @tipo_primario, @tipo_secundario,
            @hp, @ataque, @defesa, @ataque_especial, @defesa_especial, @velocidade);
END
GO

-- Apaga um Pokemon. As evolucoes em que e "seguinte" sao apagadas aqui;
-- habilidades, movimentos e evolucoes em que e "anterior" saem por ON DELETE CASCADE
CREATE OR ALTER PROCEDURE sp_remover_pokemon @numero INT AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM evolucao WHERE numero_pokedex_seguinte = @numero;
        DELETE FROM pokemon  WHERE numero_pokedex = @numero;
        IF @@ROWCOUNT = 0
            THROW 50001, N'Pokémon não encontrado.', 1;
    COMMIT;
END
GO

/* ============================ TRIGGERS =========================== */
-- Valida os dados de um Pokemon inserido/alterado
CREATE OR ALTER TRIGGER trg_pokemon_validar ON pokemon AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE numero_pokedex NOT BETWEEN 1 AND 9999)
        THROW 50002, N'O número tem de estar entre 1 e 9999.', 1;
    IF EXISTS (SELECT 1 FROM inserted WHERE LTRIM(RTRIM(nome)) = '' OR LTRIM(RTRIM(categoria)) = '')
        THROW 50002, N'O nome e a categoria não podem ficar vazios.', 1;
    -- So letras (com acentos), espaco e . : ' - (a categoria tambem pode ter numeros)
    IF EXISTS (SELECT 1 FROM inserted WHERE nome LIKE '%[0-9]%')
        THROW 50002, N'O nome não pode ter números.', 1;
    IF EXISTS (SELECT 1 FROM inserted
               WHERE nome COLLATE Latin1_General_CI_AS LIKE '%[^a-z0-9 .:''-]%'
                  OR categoria COLLATE Latin1_General_CI_AS LIKE '%[^a-z0-9 .:''-]%')
        THROW 50002, N'O nome e a categoria só podem ter letras, espaços e . : '' - (a categoria também aceita números)', 1;
    IF EXISTS (SELECT 1 FROM inserted WHERE altura <= 0 OR peso <= 0)
        THROW 50002, N'A altura e o peso têm de ser maiores que 0.', 1;
    IF EXISTS (SELECT 1 FROM inserted
               WHERE hp NOT BETWEEN 1 AND 255 OR ataque NOT BETWEEN 1 AND 255
                  OR defesa NOT BETWEEN 1 AND 255 OR ataque_especial NOT BETWEEN 1 AND 255
                  OR defesa_especial NOT BETWEEN 1 AND 255 OR velocidade NOT BETWEEN 1 AND 255)
        THROW 50002, N'As estatísticas têm de estar entre 1 e 255.', 1;
END
GO

-- Um Pokemon tem no maximo 3 habilidades
CREATE OR ALTER TRIGGER trg_max_habilidades ON pokemon_habilidade AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM pokemon_habilidade
               WHERE numero_pokedex IN (SELECT numero_pokedex FROM inserted)
               GROUP BY numero_pokedex HAVING COUNT(*) > 3)
        THROW 50002, N'Um Pokémon não pode ter mais de 3 habilidades.', 1;
END
GO

-- Evolucoes coerentes: uma linha evolutiva pertence a uma so cadeia e nao tem ciclos
CREATE OR ALTER TRIGGER trg_evolucao_validar ON evolucao AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Evolucoes com um Pokemon em comum tem de estar na mesma cadeia
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN evolucao e
                 ON e.numero_pokedex_anterior IN (i.numero_pokedex_anterior, i.numero_pokedex_seguinte)
                 OR e.numero_pokedex_seguinte IN (i.numero_pokedex_anterior, i.numero_pokedex_seguinte)
               WHERE e.cadeia_evolutiva_id <> i.cadeia_evolutiva_id)
        THROW 50002, N'Um Pokémon não pode pertencer a mais de uma cadeia evolutiva.', 1;

    -- Segue as evolucoes a partir do "seguinte": se voltar ao "anterior", ha um ciclo
    DECLARE @ciclo BIT = 0;
    WITH caminho AS (
        SELECT numero_pokedex_anterior AS inicio, numero_pokedex_seguinte AS atual
        FROM inserted
        UNION ALL
        SELECT c.inicio, e.numero_pokedex_seguinte
        FROM caminho c
        JOIN evolucao e ON e.numero_pokedex_anterior = c.atual
        WHERE c.atual <> c.inicio
    )
    SELECT @ciclo = 1 FROM caminho WHERE atual = inicio;
    IF @ciclo = 1
        THROW 50002, N'Esta evolução criaria um ciclo.', 1;
END
GO

SET NOEXEC OFF;
GO
