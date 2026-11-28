extends Control
class_name Motor_electrico
@export var Salida_texto:RichTextLabel
@export var Selection_tab:TabContainer
var errores: int = 0

#region / variables del caso 1
@export var C1_Carga:LineEdit # Kg carga
@export var C1_Velocidad:LineEdit # Velocidad metros por segundo (ms)
@export var C1_Voltaje_estrella:LineEdit
@export var C1_Voltaje_triangulo:LineEdit
@export var C1_Par_polos:LineEdit
@export var C1_HP:LineEdit
var lista_valores_1:Array = []
#endregion

#region / variables del caso 2
@export var C2_Carga_kg:LineEdit
@export var C2_Velocidad:LineEdit
@export var C2_Par_polos:LineEdit
var Lista_valores_2:Array = []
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
var v_max_ms := 0.0
var conexion_texto := ""
var v_fase_v := 0.0                 # voltaje por bobina en la conexión elegida
var i_fase_a := 0.0                 # corriente por bobina en la conexión elegida
#endregion
#endregion

func _on_botoncalculo_pressed() -> void:
	Salida_texto.newline()
	var Verificar_caso_1:Dictionary = {"Carga":C1_Carga, "Velocidad":C1_Velocidad
	, "Voltaje estrella":C1_Voltaje_estrella, "Voltaje triangulo":C1_Voltaje_triangulo
	, "Par de polos":C1_Par_polos, "HP":C1_HP} # Verificar lineas de texto del caso 1
	var Verificar_caso_2:Dictionary = {"Carga":C2_Carga_kg, "Velocidad":C2_Velocidad,
	"Par polos":C2_Par_polos} # Verificar lineas de texto caso 2
	errores = 0 # contador de errores en los datos de entrada
	lista_valores_1.clear() # Limpiar lista de datos para nuevo calculo caso 1
	Lista_valores_2.clear() # Limpiar lista de datos para nuevo calculo caso 2
	limpiar_resultados() # Limpiar datos de salida para nuevo calculo
	var Current_selection = Selection_tab.current_tab
	if Current_selection == 0:
		Salida_texto.add_text("/// Mostrando datos obtenidos caso: 1 /// \n")
		for i in Verificar_caso_1:
			var valor:String = Verificar_caso_1[i].text.strip_edges()
			if valor.is_empty():
				Salida_texto.add_text("Error /// %s: Sin asignar\n" % i)
				errores += 1
			elif !valor.is_valid_float():
				Salida_texto.add_text("Error /// %s: Valor no numérico: (%s)\n" % [i, valor])
				errores += 1
			elif valor.to_float() <= 0:
				Salida_texto.add_text("Error /// %s: debe ser un valor mayor a 0 (%s) \n" % [i, valor])
				errores += 1
			elif i == "Par de polos" and !valor.is_valid_int():
				Salida_texto.add_text("Error /// %s debe ser un numero entero: %s\n" % [i, valor])
				errores += 1
			else:
				lista_valores_1.append([i, valor.to_float()])
				Salida_texto.add_text("%s : %s\n" % [i, valor.to_float()])
		if errores == 0:
			Salida_texto.add_text(" /// Datos con errores: %d \n" % errores)
			errores = 0
			Asignar_valores(0)
	else:
		Salida_texto.add_text("/// Mostrando datos obtenidos caso: 2 \n")
		for i in Verificar_caso_2:
			var valor:String = Verificar_caso_2[i].text.strip_edges()
			if valor.is_empty():
				Salida_texto.add_text("Error /// %s: Sin asignar \n" % i)
				errores += 1
			elif !valor.is_valid_float():
				Salida_texto.add_text("Error /// %s: Valor no numerico: (%s) \n" % [i, valor])
				errores += 1
			elif valor.to_float() <= 0:
				Salida_texto.add_text("Error /// %s: debe ser un valor mayor a 0 (%s) \n" % [i, valor])
				errores += 1
			elif i == "Par polos" and !valor.is_valid_int():
				Salida_texto.add_text("Error /// %s: debe ser un numero entero: %s \n" % [i, valor])
				errores += 1
			else:
				Lista_valores_2.append([i, valor.to_float()])
				Salida_texto.add_text("%s: %s \n" % [i, valor.to_float()])
		if errores == 0:
			Salida_texto.add_text(" /// Datos con errores: %d \n" % errores)
			errores = 0
			Asignar_valores(1)

func Asignar_valores(caso:int):
	if caso == 0:
		for i in lista_valores_1:
			match i[0]:
				"Carga": Carga_kg = i[1]
				"Velocidad":Velocidad_ms = i[1]
				"Voltaje estrella":Volt_est = i[1]
				"Voltaje triangulo":Volt_tri = i[1]
				"Par de polos":Par_pol = i[1]
				"HP":HP_motor = i[1]
				_:
					Salida_texto.add_text("Error /// asignacion de valores fallida: %s \n" % i)
					break
		Caso_1(Carga_kg, Voltaje, Frecuencia, Velocidad_ms, HP_motor, Volt_tri, Volt_est, Par_pol)
	elif caso == 1:
		for i in Lista_valores_2:
			match i[0]:
				"Carga":Carga_kg = i[1]
				"Velocidad": Velocidad_ms = i[1]
				"Par polos": Par_pol = i[1]
				_:
					Salida_texto.add_text("Error /// asignacion de valores fallida: %s \n" % i)
					break
		Caso_2(Voltaje, Frecuencia, Velocidad_ms, Par_pol, Carga_kg)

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

func Mostrar_resultados(Caso:int):
	if Caso == 0: # Caso 1
		Salida_texto.add_text("/// Calculo finalizado, mostrando resultados /// \n")
		Salida_texto.add_text("Calculo ok: %s \n" % calculo_ok)
		Salida_texto.add_text("Velocidad ms deseada: %.2f m/s \n" % vel_deseada_ms)
		Salida_texto.add_text("Velocidad ms maxima: %.2f m/s \n" % v_max_ms)
		if vel_deseada_ms <= v_max_ms:
			Salida_texto.add_text("Cumple requisito de velocidad: %s \n" % true)
		else:
			Salida_texto.add_text("Cumple requisito de velocidad: %s \n" % false)
		Salida_texto.add_text("Potencia necesaria: %.2f W \n" % p_necesaria_w)
		Salida_texto.add_text("Potencia necesaria: %.2f HP \n" % p_necesaria_hp)
		Salida_texto.add_text("Potencia obtenida: %s W \n" % p_motor_w)
		Salida_texto.add_text("Cumple requisito de potencia: %s \n" % cumple)
		Salida_texto.add_text("Tipo de conexion recomendada: %s \n" % conexion_texto)
		Salida_texto.add_text("Voltaje: %.2f V \n" % v_fase_v)
		Salida_texto.add_text("Corriente: %.2f A \n" % i_fase_a)
	elif Caso == 1: # Caso 2
		Salida_texto.add_text("/// Calculo finalizado, mostrando resultados /// \n")
		Salida_texto.add_text("Calculo ok: %s \n" % calculo_ok)
		Salida_texto.add_text("Velocidad ms deseada: %.2f m/s \n" % vel_deseada_ms)
		Salida_texto.add_text("Potencia necesaria: %.2f W \n" % p_necesaria_w)
		Salida_texto.add_text("Potencia necesaria: %.2f HP \n" % p_necesaria_hp)
		Salida_texto.add_text("Voltaje estimado en estrella: %.2f V \n" % v_fase_estrella_v)
		Salida_texto.add_text("Voltaje estimado en triangulo: %.2f V \n" % v_fase_triangulo_v)
		Salida_texto.add_text("Corriente estimado en estrella: %.2f A \n" % i_fase_estrella_a)
		Salida_texto.add_text("Corriente estimado en triangulo: %.2f A \n" % i_fase_triangulo_a)
		Salida_texto.add_text("RPM estimada: %.2f RPM \n" % rpm_real)
		Salida_texto.add_text("Torque estimado: %.2f N·m \n" % torque_nm)

func Caso_1(massa_kg:float ,v_linea:float, frec:float, v_ms:float, hp:float,
	v_tri:float, v_est:float, pp:float):
	var conex = Conexion_red(v_linea, v_tri, v_est)
	if conex == INCOMPATIBLE:
		Salida_texto.newline()
		Salida_texto.add_text("Error /// Los valores de voltaje del motor no son compatibles con la red")
		return
	vel_deseada_ms = v_ms
	p_necesaria_w = Calulo_potencia_w(massa_kg, v_ms)
	p_necesaria_hp = p_necesaria_w / HP_A_W
	p_motor_w = hp * HP_A_W
	cumple = p_necesaria_w <= p_motor_w
	v_max_ms = velocidad_maxima_ms(p_motor_w, massa_kg)
	conexion_texto = Nombre_conexion(conex)
	_calcular_electrico(p_motor_w,v_linea, frec, pp)
	if conex == Conexion.Estrella:
		v_fase_v = v_fase_estrella_v
		i_fase_a = i_fase_estrella_a
	else:
		v_fase_v = v_fase_triangulo_v
		i_fase_a = i_fase_triangulo_a
	calculo_ok = true
	Mostrar_resultados(0)

func Caso_2(v_linea:float, frec:float, v_ms:float, pp:float, masa_kg:float):
	vel_deseada_ms = v_ms
	p_necesaria_w = Calulo_potencia_w(masa_kg, v_ms)
	p_necesaria_hp = p_necesaria_w / HP_A_W
	_calcular_electrico(p_necesaria_w, v_linea, frec, pp)
	calculo_ok = true
	Mostrar_resultados(1)

func _on_boton_limpiar_datos_pressed() -> void:
	C1_Carga.clear()
	C1_Velocidad.clear()
	C1_Voltaje_estrella.clear()
	C1_Voltaje_triangulo.clear()
	C1_Par_polos.clear()
	C1_HP.clear()
	C2_Velocidad.clear()
	C2_Carga_kg.clear()
	C2_Par_polos.clear()

func _on_botonlimpiar_salida_pressed() -> void:
	Salida_texto.clear()

func _on_buttoncopy_pressed() -> void:
	DisplayServer.clipboard_set(Salida_texto.get_parsed_text())
