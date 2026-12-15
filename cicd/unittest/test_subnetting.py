"""Unit tests voor subnetting.py  ->  python -m unittest -v test_subnetting"""
import unittest
import subnetting as sn


class TestSubnetting(unittest.TestCase):
    def test_prefix(self):
        self.assertEqual(sn.get_prefix(2), 30)
        self.assertEqual(sn.get_prefix(50), 26)
        self.assertEqual(sn.get_prefix(62), 26)
        self.assertEqual(sn.get_prefix(63), 25)
        self.assertEqual(sn.get_prefix(250), 24)

    def test_invalid_input(self):
        for bad in (1, 0, 251, -5):
            with self.assertRaises(ValueError):
                sn.get_prefix(bad)

    def test_subnet_mask(self):
        self.assertEqual(sn.get_subnet_mask(24), "255.255.255.0")
        self.assertEqual(sn.get_subnet_mask(26), "255.255.255.192")
        self.assertEqual(sn.get_subnet_mask(30), "255.255.255.252")

    def test_addresses(self):
        self.assertEqual(sn.get_total_addresses(26), 64)
        self.assertEqual(sn.get_usable_addresses(26), 62)
        self.assertEqual(sn.get_usable_addresses(30), 2)

    def test_first_subnet(self):
        s = sn.get_subnets(26)[0]
        self.assertEqual(s["network"], "192.168.0.0")
        self.assertEqual(s["first_host"], "192.168.0.1")
        self.assertEqual(s["last_host"], "192.168.0.62")
        self.assertEqual(s["broadcast"], "192.168.0.63")

    def test_subnet_table(self):
        table = sn.get_subnets(26)
        self.assertEqual(len(table), 4)
        self.assertEqual(table[3]["network"], "192.168.0.192")
        self.assertEqual(table[3]["broadcast"], "192.168.0.255")
        self.assertEqual(len(sn.get_subnets(30)), 64)


if __name__ == "__main__":
    unittest.main()
