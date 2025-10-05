// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title KipuBank - bovedas de depositos en ETH con limites por retiro y tope global
/// @author zxcvbs1
/// @notice Los usuarios pueden depositar ETH en una boveda personal y retirarlo
///         sujeto a un umbral fijo por transaccion y a un tope global de depositos.


contract KipuBank {
    /*//////////////////////////////////////////////////////////////
                               ERRORES
    //////////////////////////////////////////////////////////////*/

    /// @notice Monto cero no permitido.
    error MontoCero();

    /// @notice El deposito propuesto excede el tope global (bankCap).
    /// @param totalPropuesto nuevo total global si se aceptara el deposito
    /// @param bankCap tope global configurado al deploy
    error ExcedeTopeBanco(uint256 totalPropuesto, uint256 bankCap);

    /// @notice El retiro excede el umbral maximo por transaccion.
    /// @param monto monto solicitado
    /// @param topeRetiro umbral configurado al deploy
    error ExcedeTopeRetiro(uint256 monto, uint256 topeRetiro);

    /// @notice Saldo insuficiente en la boveda del remitente.
    /// @param saldo saldo actual
    /// @param monto monto solicitado
    error SaldoInsuficiente(uint256 saldo, uint256 monto);

    /// @notice Fallo la transferencia nativa (call devolvio false).
    error TransferenciaNativaFallida();

    /// @notice Inicializacion invalida (parametros incoherentes).
    error InicializacionInvalida();

    /// @notice Reentrancia detectada.
    error Reentrancia();

    /*//////////////////////////////////////////////////////////////
                          CONSTANTES / INMUTABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice Version semantica del contrato (informativa).
    string public constant VERSION = "1.0.0";

    /// @notice Umbral maximo por retiro (Wei). Fijado al despliegue.
    /// @dev Inmutable para ser mas eficiente en gas; se inyecta en el bytecode al deploy.
    uint256 public immutable topeRetiro;

    /// @notice Tope global de depositos (Wei). Fijado al despliegue.
    /// @dev Inmutable para evitar setters y ahorrar gas.
    uint256 public immutable bankCap;

    /*//////////////////////////////////////////////////////////////
                           VARIABLES DE ESTADO
    //////////////////////////////////////////////////////////////*/

    /// @notice Suma de todos los saldos (Wei).
    uint256 public totalDepositos;

    /// @notice Saldo en boveda por usuario (Wei).
    mapping(address => uint256) private _boveda;

    /// @notice Contadores por usuario.
    struct ContadoresUsuario {
        uint64 depositos;
        uint64 retiros;
    }
    /// @notice Mapeo de contadores por usuario (depositos y retiros).
    mapping(address => ContadoresUsuario) private _contadores;

    /// @notice Contadores globales (informativos).
    /// @notice Contador global de depositos.
    uint64 public totalConteoDepositos;
    /// @notice Contador global de retiros.
    uint64 public totalConteoRetiros;

    /*//////////////////////////////////////////////////////////////
                                EVENTOS
    //////////////////////////////////////////////////////////////*/

    /// @notice Emitido en un deposito exitoso.
    /// @param cuenta cuenta del depositante
    /// @param monto monto depositado (Wei)
    /// @param nuevoSaldo saldo del usuario luego del deposito (Wei)
    event Depositado(address indexed cuenta, uint256 monto, uint256 nuevoSaldo);

    /// @notice Emitido en un retiro exitoso.
    /// @param cuenta titular que retira
    /// @param monto monto retirado (Wei)
    /// @param nuevoSaldo saldo del usuario luego del retiro (Wei)
    event Retirado(address indexed cuenta, uint256 monto, uint256 nuevoSaldo);

    /*//////////////////////////////////////////////////////////////
                               REENTRANCIA
    //////////////////////////////////////////////////////////////*/

    // Guard simple estilo OZ (pero minimo y local al contrato).
    /// @dev Marcador de estado para el guard de reentrancia: no ingresado.
    uint256 private constant _NO_INGRESADO = 1;
    /// @dev Marcador de estado para el guard de reentrancia: en ejecucion.
    uint256 private constant _EN_EJECUCION = 2;
    /// @dev Estado actual del guard de reentrancia.
    uint256 private _estado = _NO_INGRESADO;

    /// @notice Evita reentradas en funciones sensibles.
    /// @dev Revierte con `Reentrancia()` si ya se encuentra en ejecucion.
    modifier sinReentrancia() {
        if (_estado == _EN_EJECUCION) revert Reentrancia();
        _estado = _EN_EJECUCION;
        _;
        _estado = _NO_INGRESADO;
    }

    /*//////////////////////////////////////////////////////////////
                               MODIFICADORES
    //////////////////////////////////////////////////////////////*/

    /// @notice Verifica que el deposito no supere el tope global.
    /// @param monto monto a depositar (Wei)
    modifier dentroTopeBanco(uint256 monto) {
        if (monto == 0) revert MontoCero();
        uint256 proposed = totalDepositos + monto;
        if (proposed > bankCap) revert ExcedeTopeBanco(proposed, bankCap);
        _;
    }

    /// @notice Verifica que el retiro no supere el umbral por transaccion.
    /// @param monto monto a retirar en Wei
    modifier dentroTopeRetiro(uint256 monto) {
        if (monto == 0) revert MontoCero();
        if (monto > topeRetiro) revert ExcedeTopeRetiro(monto, topeRetiro);
        _;
    }

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @param _topeRetiroWei umbral maximo por retiro en Wei
    /// @param _bankCapWei tope global de depositos en Wei
    constructor(uint256 _topeRetiroWei, uint256 _bankCapWei) {
        // Validaciones basicas de coherencia
        if (_topeRetiroWei == 0 || _bankCapWei == 0) revert InicializacionInvalida();
        if (_topeRetiroWei > _bankCapWei) revert InicializacionInvalida();

        topeRetiro = _topeRetiroWei;
        bankCap = _bankCapWei;
    }

    /*//////////////////////////////////////////////////////////////
                            RECEPCION DE ETH
    //////////////////////////////////////////////////////////////*/

    /// @notice Recibe ETH sin calldata y lo trata como un deposito.
    /// @dev Llama a la ruta estandar de deposito para no duplicar logica.
    receive() external payable dentroTopeBanco(msg.value) {
        _depositar(msg.sender, msg.value);
    }

    /// @notice Fallback (con calldata) - permite depositar enviando ETH con data.
    /// @dev Si quieres rechazar depositos con calldata, comenta esta funcion.
    fallback() external payable dentroTopeBanco(msg.value) {
        _depositar(msg.sender, msg.value);
    }

    /*//////////////////////////////////////////////////////////////
                           INTERFAZ PUBLICA/EXTERNAL
    //////////////////////////////////////////////////////////////*/

    /// @notice Deposita ETH explicitamente mediante una llamada.
    /// @dev `external payable` (requisito del enunciado).
    function depositar() external payable dentroTopeBanco(msg.value) {
        _depositar(msg.sender, msg.value);
    }

    /// @notice Retira parte de tu saldo, respetando el umbral por transaccion.
    /// @param monto monto a retirar en Wei
    function retirar(uint256 monto)
        external
        sinReentrancia
        dentroTopeRetiro(monto)
    {
        uint256 bal = _boveda[msg.sender];
        if (bal < monto) revert SaldoInsuficiente(bal, monto);

        // --------- Effects
        unchecked {
            _boveda[msg.sender] = bal - monto;
            totalDepositos -= monto;
            _contadores[msg.sender].retiros += 1;
            totalConteoRetiros += 1;
        }

        emit Retirado(msg.sender, monto, _boveda[msg.sender]);

        // --------- Interactions
        (bool ok, ) = msg.sender.call{value: monto}("");
        if (!ok) revert TransferenciaNativaFallida();
    }

    /// @notice Devuelve el saldo de un usuario.
    /// @param cuenta direccion a consultar
    /// @return saldo saldo en Wei
    function saldoDe(address cuenta) external view returns (uint256 saldo) {
        return _boveda[cuenta];
    }

    /// @notice Retorna cuanto espacio queda disponible hasta el tope global.
    function capacidadDisponibleDelBanco() external view returns (uint256) {
        return bankCap - totalDepositos;
    }

    /// @notice Recupera los contadores de un usuario.
    /// @return depositos cantidad de depositos
    /// @return retiros cantidad de retiros
    function contadoresDeUsuario(address cuenta)
        external
        view
        returns (uint64 depositos, uint64 retiros)
    {
        ContadoresUsuario memory c = _contadores[cuenta];
        return (c.depositos, c.retiros);
    }

    /*//////////////////////////////////////////////////////////////
                           LOGICA PRIVADA
    //////////////////////////////////////////////////////////////*/

    /// @notice Logica interna de deposito
    /// @param from depositante
    /// @param amount monto en Wei
    /// @dev `private` para cumplir el requisito y mantener DRY.
    function _depositar(address from, uint256 amount) private {
        // Effects
        unchecked {
            _boveda[from] += amount;
            totalDepositos += amount;
            _contadores[from].depositos += 1;
            totalConteoDepositos += 1;
        }

        emit Depositado(from, amount, _boveda[from]);
        // Interactions: no hay (ETH ya esta en el contrato).
    }
}
