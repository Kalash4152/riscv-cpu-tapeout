import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, Timer

BIT_NS = 8700


async def receive(dut, length):
    data = bytearray()
    for _ in range(length):
        await FallingEdge(dut.serial_tx)
        await Timer(BIT_NS // 2, unit="ns")
        assert int(dut.serial_tx.value) == 0
        value = 0
        for bit in range(8):
            await Timer(BIT_NS, unit="ns")
            value |= int(dut.serial_tx.value) << bit
        await Timer(BIT_NS, unit="ns")
        assert int(dut.serial_tx.value) == 1
        data.append(value)
    return bytes(data)


async def send(dut, data):
    for value in data:
        for bit in [0, *((value >> n) & 1 for n in range(8)), 1]:
            dut.ui_in.value = bit << 1
            await Timer(BIT_NS, unit="ns")


@cocotb.test(timeout_time=15, timeout_unit="ms")
async def test_uart(dut):
    dut.ui_in.value = 2
    dut.uio_in.value = 0
    dut.ena.value = 1
    dut.rst_n.value = 0
    cocotb.start_soon(Clock(dut.clk, 50, unit="ns").start())
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    boot = await receive(dut, 33)
    expected = b"".join(bytes([165,c,y,0,0,0,0,t]) for c,y,t in
                        [(10,20,10),(7,60,4),(135,60,4),(9,60,10)])
    assert boot == expected + b"B"
    for c,a,b,value,flags,ticks in [(128,255,1,0,3,3),(135,254,3,762,0,4),(9,254,3,65530,4,10)]:
        response = cocotb.start_soon(receive(dut,8))
        await send(dut,[c,a,b])
        assert await response == bytes([165,c])+value.to_bytes(4,"little")+bytes([flags,ticks])
    assert int(dut.uio_oe.value) == 0
    assert int(dut.uo_out.value) & 24 == 16
