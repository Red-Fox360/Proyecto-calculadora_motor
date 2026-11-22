extends Control
class_name Motor_electrico
@export var Salida_texto:RichTextLabel
@export var Selection_tab:TabContainer
var errores: int = 0

@onready var Verificar_caso_1:Dictionary = {"Carga":Carga, "Velocidad":Velocidad
	, "Voltaje estrella":Voltaje_estrella, "Voltaje triangulo":Voltaje_triangulo
	, "Par de polos":Par_polos, "HP":HP} # Verificar lineas de texto del caso 1

#region / variables del caso 1
@export var Carga:LineEdit # Kg carga
@export var Velocidad:LineEdit # Velocidad metros por segundo (ms)
@export var Voltaje_estrella:LineEdit
@export var Voltaje_triangulo:LineEdit
@export var Par_polos:LineEdit
@export var HP:LineEdit
var lista_valores_1:Array = []
#endregion

#region / Variables de calculos
#region / constantes
const HP_A_W := 745.7
const G := 9.81
# Valores estimados típicos (no medidos)
const EF_TRANSM := 0.9 
const COS_PHI := 0.85
const EF_MOTOR := 0.85
const DESLIZAMIENTO := 0.04
const TOLERANCIA_VOLTAJE := 0.05
const INCOMPATIBLE = -1
#endregion
#region / Variables de entrada
enum Conexion {Estrella, Triangulo}
var Voltaje:int = 380 # Voltaje fuente
var Frecuencia:int = 50 # Frecuencia fuente
var Carga_kg:float
var Velocidad_ms:float
var Volt_est:float
var Volt_tri:float
var Par_pol:int
var HP_motor:float
#endregion
#region / Variables de salida
# INICIO: VARIABLES DE RESULTADOS
var calculo_ok := false

# Ambos casos
var vel_deseada_ms := 0.0
var p_necesaria_w := 0.0
var p_necesaria_hp := 0.0
var i_linea_a := 0.0
var rpm_real := 0.0
var torque_nm := 0.0
var v_fase_estrella_v := 0.0
var i_fase_estrella_a := 0.0
var v_fase_triangulo_v := 0.0
var i_fase_triangulo_a := 0.0

# Solo caso 1
var cumple := false
var p_motor_w := 0.0
var carga_pct := 0.0                # % de la potencia del motor que usa la carga
var v_max_ms := 0.0
var conexion_texto := ""
var v_fase_v := 0.0                 # voltaje por bobina en la conexión elegida
var i_fase_a := 0.0                 # corriente por bobina en la conexión elegida
#endregion
#endregion

func _on_botoncalculo_pressed() -> void:
	errores = 0
	lista_valores_1.clear()
	limpiar_resultados()
	var Current_selection = Selection_tab.current_tab
	if Current_selection == 0:
		Salida_texto.newline()
		Salida_texto.add_text("/// Mostrando datos obtenidos ///")
		Salida_texto.newline()
		for i in Verificar_caso_1:
			var valor:String = Verificar_caso_1[i].text.strip_edges()
			if valor.is_empty():
				Salida_texto.add_text("Error /// %s : Sin asignar\n" % i)
				errores += 1
			elif !valor.is_valid_float():
				Salida_texto.add_text("Error /// %s : Valor no numérico : (%s)\n" % [i, valor])
				errores += 1
			elif i == "Par de polos" and !valor.is_valid_int():
				Salida_texto.add_text("Error /// %s debe ser un numero entero: %s\n" % [i, valor])
				errores += 1
			else:
				lista_valores_1.append([i, valor.to_float()])
				Salida_texto.add_text("%s : %s\n" % [i, valor.to_float()])
		if errores == 0:
			Salida_texto.add_text(" /// Datos con errores: %d" % errores)
			errores = 0
			Asignar_valores()
	else:
		pass

func Asignar_valores():
	for i in lista_valores_1:
		match i[0]:
			"Carga": 
				Carga_kg = i[1]
			"Velocidad":
				Velocidad_ms = i[1]
			"Voltaje estrella":
				Volt_est = i[1]
			"Voltaje triangulo":
				Volt_tri = i[1]
			"Par de polos":
				Par_pol = i[1]
			"HP":
				HP_motor = i[1]
			_:
				Salida_texto.newline()
				Salida_texto.add_text("Error /// Valores")
				break
	Caso_1(Voltaje, Frecuencia, Velocidad_ms, HP_motor, Volt_tri, Volt_est, Par_pol)

func limpiar_resultados() -> void:
	calculo_ok = false
	vel_deseada_ms = 0.0
	p_necesaria_w = 0.0
	p_necesaria_hp = 0.0
	i_linea_a = 0.0
	rpm_real = 0.0
	torque_nm = 0.0
	v_fase_estrella_v = 0.0
	i_fase_estrella_a = 0.0
	v_fase_triangulo_v = 0.0
	i_fase_triangulo_a = 0.0
	cumple = false
	p_motor_w = 0.0
	carga_pct = 0.0
	v_max_ms = 0.0
	conexion_texto = ""
	v_fase_v = 0.0
	i_fase_a = 0.0

func Calulo_potencia_w(masa_kg: float, v_ms: float) -> float:
	return masa_kg * G * v_ms / EF_TRANSM

func velocidad_maxima_ms(p_motor: float, masa_kg: float) -> float:
	return p_motor * EF_TRANSM / (masa_kg * G)

func Nombre_conexion(conexion):
	return "Estrella" if conexion == Conexion.Estrella else "Triángulo"

func _calcular_electrico(p_salida_w: float, v_linea: float, frecuencia: float,
		pares_polos) -> void:
	var i_linea = (p_salida_w / EF_MOTOR) / (sqrt(3) * v_linea * COS_PHI)
	i_linea_a = i_linea
	v_fase_estrella_v = v_linea / sqrt(3)
	i_fase_estrella_a = i_linea
	v_fase_triangulo_v = v_linea
	i_fase_triangulo_a = i_linea / sqrt(3)

	var rpm_sinc = 60.0 * frecuencia / pares_polos
	rpm_real = rpm_sinc * (1.0 - DESLIZAMIENTO)
	torque_nm = p_salida_w / (rpm_real * TAU / 60.0)

func Conexion_red(v_linea, v_tri, v_est):
	if absf(v_linea - v_tri) / v_tri <= TOLERANCIA_VOLTAJE:
		return Conexion.Triangulo
	if absf(v_linea - v_est) / v_est <= TOLERANCIA_VOLTAJE:
		return Conexion.Estrella
	return INCOMPATIBLE

func Mostrar_resultados():
	Salida_texto.newline()
	Salida_texto.add_text("/// Calculo finalizado, mostrando resultados ///")
	Salida_texto.newline()
	Salida_texto.add_text("Calculo ok: %s" % calculo_ok)
	Salida_texto.newline()
	Salida_texto.add_text("Velocidad ms deseada: %.2f" % vel_deseada_ms)
	Salida_texto.newline()
	Salida_texto.add_text("Velocidad ms maxima: %.2f" % v_max_ms)
	if vel_deseada_ms <= v_max_ms:
		Salida_texto.newline()
		Salida_texto.add_text("Cumple requisito de velocidad: %s" % true)
	else:
		Salida_texto.newline()
		Salida_texto.add_text("Cumple requisito de velocidad: %s" % false)
	Salida_texto.newline()
	Salida_texto.add_text("Potencia necesaria (W): %.2f" % p_necesaria_w)
	Salida_texto.newline()
	Salida_texto.add_text("Potencia necesaria (HP): %.2f" % p_necesaria_hp)
	Salida_texto.newline()
	Salida_texto.add_text("Cumple requisito de potencia: %s" % cumple)
	Salida_texto.newline()
	Salida_texto.add_text("Tipo de conexion recomendada: %s" % conexion_texto)
	Salida_texto.newline()
	Salida_texto.add_text("Voltaje: %.2f (V)" % v_fase_v)
	Salida_texto.newline()
	Salida_texto.add_text("Corriente: %.2f (A)" % i_fase_a)

func Caso_1(v_linea:float, frec:float, v_ms:float, hp:float, v_tri:float, v_est:float, pp:float):
	var conex = Conexion_red(v_linea, v_tri, v_est)
	if conex == INCOMPATIBLE:
		Salida_texto.newline()
		Salida_texto.add_text("Error /// Los valores de voltaje del motor no son compatibles con la red")
		return
	vel_deseada_ms = v_ms
	p_necesaria_w = Calulo_potencia_w(Carga_kg, v_ms)
	p_necesaria_hp = p_necesaria_w / HP_A_W
	p_motor_w = hp * HP_A_W
	cumple = p_necesaria_w <= p_motor_w
	v_max_ms = velocidad_maxima_ms(p_motor_w, Carga_kg)
	conexion_texto = Nombre_conexion(conex)
	_calcular_electrico(p_motor_w,v_linea, frec, pp)
	if conex == Conexion.Estrella:
		v_fase_v = v_fase_estrella_v
		i_fase_a = i_fase_estrella_a
	else:
		v_fase_v = v_fase_triangulo_v
		i_fase_a = i_fase_triangulo_a
	calculo_ok = true
	Mostrar_resultados()

func _on_boton_limpiar_datos_pressed() -> void:
	Carga.clear()
	Velocidad.clear()
	Voltaje_estrella.clear()
	Voltaje_triangulo.clear()
	Par_polos.clear()
	HP.clear()

func _on_botonlimpiar_salida_pressed() -> void:
	Salida_texto.clear()
