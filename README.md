# KipuBank

Contrato para depositar ETH en una boveda personal, con limites y practicas de seguridad.

- Limite global de depositos (`bankCap`) y limite por retiro (`topeRetiro`) configurados al deploy.
- Eventos en depositos y retiros, contadores por usuario y globales.
- Errores custom y patron checks-effects-interactions. Guardia de reentrancia en retiros.

## Descripcion

- Boveda por usuario: mapping `_boveda[address] -> saldo`.
- Limites:
  - `topeRetiro` (immutable): maximo por retiro.
  - `bankCap` (immutable): tope global de depositos.
- Contadores:
  - Usuario: `depositos`, `retiros`.
  - Global: `totalConteoDepositos`, `totalConteoRetiros`.
- Principales funciones:
  - `depositar()` external payable
  - `retirar(uint256 monto)` external
  - `saldoDe(address cuenta)` external view
  - `capacidadDisponibleDelBanco()` external view
  - `contadoresDeUsuario(address cuenta)` external view

## Despliegue con Remix

1) Preparar
- Abrir Remix en el navegador: https://remix.ethereum.org
- Crear archivo `contracts/KipuBank.sol` y pegar el codigo del contrato (el contrato se llama `KipuBank`).
- Pestana Solidity Compiler:
  - Version: `0.8.24`
  - Enable optimization: `true`
  - Runs: `200`
  - Compilar.

2) Deploy
- Pestana Deploy & Run Transactions:
  - Environment: `Injected Provider - MetaMask`.
  - Seleccionar la testnet (ej: Sepolia) en MetaMask.
  - Contrato: `KipuBank` (archivo `contracts/KipuBank.sol`).
  - Constructor:
    - `_topeRetiroWei` (ej: `1 ether` o `1000000000000000000`).
    - `_bankCapWei` (ej: `100 ether` o `100000000000000000000`).
  - Click `Deploy` y confirmar en la wallet.
  - Guardar la direccion desplegada.

## Verificacion en block explorer

- Ir al explorer de la red (ej: https://sepolia.etherscan.io).
- Verify & Publish:
  - Address: direccion del contrato desplegado.
  - Compiler: `v0.8.24+commit` (exacto).
  - License: MIT.
  - Optimization: enabled (runs 200).
  - Metodo: pegar el codigo desde Remix (single file) o usar Standard JSON input.
  - Contract name: `KipuBank`.
  - File: `contracts/KipuBank.sol`.

## Como interactuar en Remix

- Depositar
  - En `Value`, ingresar el monto (ej: `0.1 ether`).
  - Click `depositar`.

- Retirar
  - Click `retirar`, pasando el monto en wei (ej: `50000000000000000` para 0.05 ether).

- Consultas
  - `saldoDe(cuenta)` devuelve el saldo en wei.
  - `capacidadDisponibleDelBanco()` indica el espacio restante hasta `bankCap`.
  - `contadoresDeUsuario(cuenta)` devuelve `(depositos, retiros)`.
  - Lecturas directas utiles: `bankCap()`, `topeRetiro()`, `totalDepositos()`, `totalConteoDepositos()`, `totalConteoRetiros()`.

## Direccion desplegada (testnet)

- Red: Sepolia (o la testnet que elijas)
- Direccion: 0xXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
- Codigo verificado: https://sepolia.etherscan.io/address/0xXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX

## Notas

- Si no queres aceptar depositos con calldata, elimina la funcion `fallback`.
- Los limites son en wei. En Remix podes usar `ether`: `1 ether`, `0.5 ether`, etc.
- Errores comunes:
  - `ExcedeTopeBanco`: el deposito supera el tope global `bankCap`.
  - `ExcedeTopeRetiro`: el monto supera el tope por transaccion `topeRetiro`.
  - `SaldoInsuficiente`: el saldo no alcanza.
  - `TransferenciaNativaFallida`: el envio de ETH fallo.

